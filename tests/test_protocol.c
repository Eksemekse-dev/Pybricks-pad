// Tests how the firmware parses messages from the phone. See tests/run.sh.
#include <assert.h>
#include <stdio.h>

#include "../firmware/overlay/pybricks/iodevices/pb_type_iodevices_phonepad.c"

static phonepad_control_t *get(const char *name) {
    return find_control(name, strlen(name));
}

int main(void) {
    mp_obj_t keep = 1;
    phonepad_make_new(&pb_type_iodevices_PhoneLink, 1, 0, &keep);
    stub_connected = true;

    // Button "gaz" down and slider "skret" at -50 in one message.
    const uint8_t msg[] = { 3, 1, 'g', 'a', 'z', 0x80 | 5, (uint8_t)-50, 's', 'k', 'r', 'e', 't' };
    assert(handle_app_data(PHONEPAD_MAGIC, sizeof(msg), msg) == PBIO_SUCCESS);
    assert(get("gaz")->value == 1 && get("gaz")->presses == 1);
    assert(get("skret")->value == -50 && get("skret")->presses == 0);

    // Periodic resend of the same state must not count as a new press.
    handle_app_data(PHONEPAD_MAGIC, sizeof(msg), msg);
    assert(get("gaz")->presses == 1 && num_controls == 2);

    // Disconnect releases buttons and keeps sliders.
    stub_connected = false;
    sync_connection();
    assert(get("gaz")->value == 0 && get("gaz")->releases == 1);
    assert(get("skret")->value == -50);

    // Without keep, sliders drop to zero too.
    keep_sliders = false;
    stub_connected = true;
    sync_connection();
    stub_connected = false;
    sync_connection();
    assert(get("skret")->value == 0);

    // Broken and foreign messages are rejected.
    const uint8_t truncated[] = { 8, 1, 'a' };
    const uint8_t empty_name[] = { 0, 1 };
    assert(handle_app_data(PHONEPAD_MAGIC, sizeof(truncated), truncated) == PBIO_ERROR_INVALID_ARG);
    assert(handle_app_data(PHONEPAD_MAGIC, sizeof(empty_name), empty_name) == PBIO_ERROR_INVALID_ARG);
    assert(handle_app_data(0, sizeof(msg), msg) == PBIO_ERROR_INVALID_ARG);

    // A full table ignores new names without overflowing.
    for (int i = 0; i < 40; i++) {
        uint8_t m[] = { 2, 1, 'x', (uint8_t)('0' + i) };
        assert(handle_app_data(PHONEPAD_MAGIC, sizeof(m), m) == PBIO_SUCCESS);
    }
    assert(num_controls == PHONEPAD_MAX_CONTROLS);

    // Advertise only while no phone is linked.
    pbio_os_state_t state = 0;
    stub_advertise_calls = 0;
    stub_connected = false;
    phonepad_process_thread(&state, NULL);
    assert(stub_advertise_calls == 1);
    stub_connected = true;
    phonepad_process_thread(&state, NULL);
    assert(stub_advertise_calls == 1);

    puts("protocol: OK");
    return 0;
}
