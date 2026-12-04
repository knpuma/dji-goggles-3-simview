#ifndef SIMVIEW_USB_H
#define SIMVIEW_USB_H

#include <stddef.h>

/// Activates the temporary USB service mode on a connected DJI Goggles 3.
///
/// This function only sends the documented DUML handshake and activation
/// command. It does not install files, change persistent firmware, or start a
/// receiver. A return value of zero means that the goggles accepted the
/// command and will re-enumerate with ADB enabled.
int simview_usb_enable_service_mode(char *error_message, size_t error_capacity);

#endif
