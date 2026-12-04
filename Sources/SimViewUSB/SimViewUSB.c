#include "SimViewUSB.h"

#include <libusb-1.0/libusb.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

enum {
    DJI_VENDOR = 0x2CA3,
    GOGGLES_PRODUCT = 0x0020,
    CONTROL_INTERFACE = 4,
    BULK_OUT = 0x04,
    BULK_IN = 0x85,
    MAX_FRAME = 128,
};

static void set_error(char *dst, size_t capacity, const char *message) {
    if (dst == NULL || capacity == 0) return;
    snprintf(dst, capacity, "%s", message != NULL ? message : "USB error");
}

static void set_error_code(char *dst, size_t capacity, const char *operation, int code) {
    if (dst == NULL || capacity == 0) return;
    snprintf(dst, capacity, "%s (%s)", operation, libusb_strerror(code));
}

static uint8_t crc8(const uint8_t *bytes, size_t length) {
    uint8_t value = 0x77;
    for (size_t i = 0; i < length; ++i) {
        value ^= bytes[i];
        for (int bit = 0; bit < 8; ++bit) {
            value = (value & 1) != 0 ? (uint8_t)((value >> 1) ^ 0x8C) : (uint8_t)(value >> 1);
        }
    }
    return value;
}

static uint16_t crc16(const uint8_t *bytes, size_t length) {
    uint16_t value = 0x3692;
    for (size_t i = 0; i < length; ++i) {
        value ^= bytes[i];
        for (int bit = 0; bit < 8; ++bit) {
            value = (value & 1) != 0 ? (uint16_t)((value >> 1) ^ 0x8408) : (uint16_t)(value >> 1);
        }
    }
    return value;
}

static size_t frame(const uint8_t *body, size_t body_length, uint8_t *output, size_t capacity) {
    const size_t total = body_length + 6;
    if (total > capacity || body_length > 240) return 0;

    output[0] = 0x55;
    output[1] = (uint8_t)(total & 0xFF);
    output[2] = (uint8_t)(((total >> 8) & 0x03) | 0x04);
    output[3] = crc8(output, 3);
    memcpy(output + 4, body, body_length);
    const uint16_t check = crc16(output, body_length + 4);
    output[body_length + 4] = (uint8_t)(check & 0xFF);
    output[body_length + 5] = (uint8_t)(check >> 8);
    return total;
}

static size_t command(uint8_t destination, uint8_t command_set, uint8_t command_id,
                      const uint8_t *payload, size_t payload_length, uint8_t acknowledgement,
                      uint16_t sequence, uint8_t *output, size_t capacity) {
    uint8_t body[64];
    if (payload_length + 7 > sizeof(body)) return 0;
    body[0] = 0x2A; // SimView host address.
    body[1] = destination;
    body[2] = (uint8_t)(sequence & 0xFF);
    body[3] = (uint8_t)(sequence >> 8);
    body[4] = acknowledgement;
    body[5] = command_set;
    body[6] = command_id;
    if (payload_length != 0) memcpy(body + 7, payload, payload_length);
    return frame(body, payload_length + 7, output, capacity);
}

static int send_packet(libusb_device_handle *handle, uint8_t endpoint,
                       const uint8_t *packet, size_t length, char *error_message,
                       size_t error_capacity) {
    int transferred = 0;
    const int result = libusb_bulk_transfer(handle, endpoint, (unsigned char *)packet,
                                            (int)length, &transferred, 1000);
    if (result != 0 || transferred != (int)length) {
        if (result == LIBUSB_ERROR_NO_DEVICE) {
            set_error(error_message, error_capacity, "Las gafas se desconectaron durante el cambio de modo USB");
        } else if (result != 0) {
            set_error_code(error_message, error_capacity, "No se pudo enviar la orden USB", result);
        } else {
            set_error(error_message, error_capacity, "La orden USB se envió incompleta");
        }
        return result == LIBUSB_ERROR_NO_DEVICE ? -2 : -1;
    }
    return 0;
}

static void drain_input(libusb_device_handle *handle) {
    unsigned char buffer[4096];
    for (int attempt = 0; attempt < 12; ++attempt) {
        int transferred = 0;
        const int result = libusb_bulk_transfer(handle, BULK_IN, buffer, sizeof(buffer), &transferred, 200);
        if (result == LIBUSB_ERROR_TIMEOUT || transferred == 0) break;
        if (result == LIBUSB_ERROR_NO_DEVICE) break;
        if (result != 0) break;
    }
}

static int has_control_endpoints(const struct libusb_interface_descriptor *interface) {
    if (interface->bInterfaceNumber != CONTROL_INTERFACE) return 0;
    int has_out = 0;
    int has_in = 0;
    for (uint8_t i = 0; i < interface->bNumEndpoints; ++i) {
        const uint8_t address = interface->endpoint[i].bEndpointAddress;
        if (address == BULK_OUT) has_out = 1;
        if (address == BULK_IN) has_in = 1;
    }
    return has_out && has_in;
}

static int find_goggles(libusb_context *context, libusb_device **result) {
    libusb_device **devices = NULL;
    const ssize_t count = libusb_get_device_list(context, &devices);
    if (count < 0) return (int)count;

    int found = LIBUSB_ERROR_NO_DEVICE;
    for (ssize_t i = 0; i < count; ++i) {
        struct libusb_device_descriptor descriptor;
        if (libusb_get_device_descriptor(devices[i], &descriptor) != 0) continue;
        if (descriptor.idVendor != DJI_VENDOR || descriptor.idProduct != GOGGLES_PRODUCT) continue;

        struct libusb_config_descriptor *configuration = NULL;
        if (libusb_get_active_config_descriptor(devices[i], &configuration) != 0) continue;
        int compatible = 0;
        for (uint8_t j = 0; j < configuration->bNumInterfaces && !compatible; ++j) {
            for (int k = 0; k < configuration->interface[j].num_altsetting; ++k) {
                if (has_control_endpoints(&configuration->interface[j].altsetting[k])) {
                    compatible = 1;
                    break;
                }
            }
        }
        libusb_free_config_descriptor(configuration);
        if (compatible) {
            *result = libusb_ref_device(devices[i]);
            found = 0;
            break;
        }
    }
    libusb_free_device_list(devices, 1);
    return found;
}

static int perform_handshake(libusb_device_handle *handle, char *error_message, size_t error_capacity) {
    static const uint8_t initial[][16] = {
        {0x2A, 0x1F, 0x10, 0x27, 0x40, 0x00, 0x01},
        {0x2A, 0x5C, 0x11, 0x27, 0x40, 0x00, 0x51, 0x04},
        {0x2A, 0x9C, 0x12, 0x27, 0x42, 0x00, 0x32, 0x00},
        {0x2A, 0x9C, 0x13, 0x27, 0x42, 0x00, 0x32, 0x31, 0x31, 0x00, 0x00, 0x00},
    };
    static const size_t initial_lengths[] = {7, 8, 8, 12};
    uint8_t packet[MAX_FRAME];
    unsigned char response[65536];
    int answer_seen = 0;

    drain_input(handle);

    // Stock goggles require a read-only identity request before accepting the
    // service handshake. This is deliberately separate from the activation
    // command: it only asks the connected DJI device to identify itself.
    {
        const uint8_t identity_payload[] = {0x00};
        const size_t identity_length = command(0x3C, 0x00, 0xFF, identity_payload,
                                               sizeof(identity_payload), 0x40, 0x2700,
                                               packet, sizeof(packet));
        if (identity_length == 0 || send_packet(handle, BULK_OUT, packet, identity_length,
                                                error_message, error_capacity) != 0) return -1;
        usleep(50 * 1000);
        for (int attempt = 0; attempt < 4; ++attempt) {
            int transferred = 0;
            const int result = libusb_bulk_transfer(handle, BULK_IN, response, sizeof(response),
                                                    &transferred, 300);
            if (result == LIBUSB_ERROR_NO_DEVICE) {
                set_error(error_message, error_capacity, "Las gafas dejaron el modo USB antes de responder");
                return -1;
            }
            if (result == LIBUSB_ERROR_TIMEOUT || transferred == 0) break;
            // The identity response is a single control packet. Do not spend
            // another 900 ms waiting for three more empty reads when the
            // goggles have already answered.
            if (result == 0 && transferred > 0) break;
        }
    }

    for (size_t i = 0; i < 4; ++i) {
        const size_t length = frame(initial[i], initial_lengths[i], packet, sizeof(packet));
        if (length == 0 || send_packet(handle, BULK_OUT, packet, length, error_message, error_capacity) != 0) return -1;
        usleep(50 * 1000);
        int transferred = 0;
        const int result = libusb_bulk_transfer(handle, BULK_IN, response, sizeof(response), &transferred, 300);
        if (result == 0 && transferred > 0) {
            for (int n = 0; n + 5 < transferred; ++n) {
                if (response[n] == '<' && memcmp(response + n, "</dji>", 6) == 0) answer_seen = 1;
            }
        } else if (result == LIBUSB_ERROR_NO_DEVICE) {
            set_error(error_message, error_capacity, "Las gafas dejaron el modo USB antes de responder");
            return -1;
        }
    }

    for (uint8_t i = 0; i < 24 && !answer_seen; ++i) {
        uint8_t body[16] = {0x2A, 0xBC, (uint8_t)(0x14 + i), 0x27, 0x40, 0x00,
                            0x4F, 0x01, 0x00, i, 0x00, 0x00, 0xE8, 0x03, 0x00, 0x00};
        const size_t length = frame(body, sizeof(body), packet, sizeof(packet));
        if (length == 0 || send_packet(handle, BULK_OUT, packet, length, error_message, error_capacity) != 0) return -1;
        usleep(60 * 1000);
        int transferred = 0;
        const int result = libusb_bulk_transfer(handle, BULK_IN, response, sizeof(response), &transferred, 300);
        if (result == 0 && transferred > 0) {
            for (int n = 0; n + 5 < transferred; ++n) {
                if (response[n] == '<' && memcmp(response + n, "</dji>", 6) == 0) answer_seen = 1;
            }
        } else if (result == LIBUSB_ERROR_NO_DEVICE) {
            set_error(error_message, error_capacity, "Las gafas dejaron el modo USB antes de responder");
            return -1;
        }
    }

    if (!answer_seen) {
        set_error(error_message, error_capacity, "Las gafas no respondieron al protocolo USB");
        return -1;
    }
    return 0;
}

int simview_usb_enable_service_mode(char *error_message, size_t error_capacity) {
    libusb_context *context = NULL;
    libusb_device *device = NULL;
    libusb_device_handle *handle = NULL;
    int interface_claimed = 0;
    int result = libusb_init(&context);
    if (result != 0) {
        set_error_code(error_message, error_capacity, "No se pudo iniciar el enlace USB", result);
        return -1;
    }

    result = find_goggles(context, &device);
    if (result != 0) {
        set_error(error_message, error_capacity, "No se encuentran las DJI Goggles 3 en USB");
        libusb_exit(context);
        return -1;
    }

    result = libusb_open(device, &handle);
    if (result != 0) {
        set_error_code(error_message, error_capacity, "No se pudo abrir la interfaz USB de las gafas", result);
        libusb_unref_device(device);
        libusb_exit(context);
        return -1;
    }
    libusb_set_auto_detach_kernel_driver(handle, 1);
    result = libusb_claim_interface(handle, CONTROL_INTERFACE);
    if (result != 0) {
        set_error_code(error_message, error_capacity, "La interfaz USB de las gafas está ocupada", result);
        libusb_close(handle);
        libusb_unref_device(device);
        libusb_exit(context);
        return -1;
    }
    interface_claimed = 1;

    result = perform_handshake(handle, error_message, error_capacity);
    if (result == 0) {
        const uint8_t payload[] = {0x01};
        uint8_t packet[MAX_FRAME];
        const size_t length = command(0x1B, 0x07, 0x64, payload, sizeof(payload), 0x40,
                                      0x2711, packet, sizeof(packet));
        // A successful activation intentionally disconnects this USB handle while the
        // goggles re-enumerate as ADB. Treat that expected disconnect as success.
        result = send_packet(handle, BULK_OUT, packet, length, error_message, error_capacity);
        if (result == -2) result = 0;
        if (result == 0) usleep(250 * 1000);
    }

    if (interface_claimed) libusb_release_interface(handle, CONTROL_INTERFACE);
    libusb_close(handle);
    libusb_unref_device(device);
    libusb_exit(context);
    return result;
}
