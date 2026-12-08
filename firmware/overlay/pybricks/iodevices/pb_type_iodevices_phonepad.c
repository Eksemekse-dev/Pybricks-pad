// SPDX-License-Identifier: MIT
// Copyright (c) 2026 pybricks-pad

// Low level half of pybricks.iodevices.PhonePad. The friendly API lives in the
// frozen module _phonepad.py. This file keeps the state of the on-screen
// controls sent by the phone and keeps the hub visible over Bluetooth while a
// program runs, so the phone can disconnect and come back at any time.

#include "py/mpconfig.h"

#if PYBRICKS_PY_IODEVICES && PYBRICKS_PY_IODEVICES_PHONEPAD

#include <string.h>

#include <pbdrv/bluetooth.h>
#include <pbio/bluetooth.h>
#include <pbio/os.h>
#include <pbsys/command.h>
#include <pbsys/status.h>

#include "py/mphal.h"
#include "py/runtime.h"

#include "iodevices.h"

// Marks app data messages that belong to PhonePad ("PP").
#define PHONEPAD_MAGIC (0x5050)
#define PHONEPAD_MAX_CONTROLS (24)
#define PHONEPAD_MAX_NAME (16)
#define PHONEPAD_FLAG_SLIDER (0x80)

typedef struct {
    char name[PHONEPAD_MAX_NAME];
    uint8_t name_len;
    bool is_slider;
    int8_t value;
    uint8_t presses;
    uint8_t releases;
} phonepad_control_t;

static phonepad_control_t controls[PHONEPAD_MAX_CONTROLS];
static uint8_t num_controls;
static bool active;
static bool keep_sliders;
static bool was_connected;
static pbio_os_process_t phonepad_process;

static phonepad_control_t *find_control(const char *name, size_t len) {
    for (uint8_t i = 0; i < num_controls; i++) {
        if (controls[i].name_len == len && !memcmp(controls[i].name, name, len)) {
            return &controls[i];
        }
    }
    return NULL;
}

static void set_value(phonepad_control_t *c, int8_t value) {
    if (!c->is_slider) {
        if (value && !c->value) {
            c->presses++;
        } else if (!value && c->value) {
            c->releases++;
        }
    }
    c->value = value;
}

// Releases all buttons when the phone goes away, so nothing stays "held".
// Sliders keep their last value only if the program asked for that.
static void sync_connection(void) {
    bool connected = pbdrv_bluetooth_host_is_connected();
    if (was_connected && !connected) {
        for (uint8_t i = 0; i < num_controls; i++) {
            if (!controls[i].is_slider || !keep_sliders) {
                set_value(&controls[i], 0);
            }
        }
    }
    was_connected = connected;
}

// Message: records of [name length | slider flag][value][name].
static pbio_error_t handle_app_data(uint16_t offset, uint32_t size, const uint8_t *data) {
    if (offset != PHONEPAD_MAGIC) {
        return PBIO_ERROR_INVALID_ARG;
    }
    sync_connection();

    while (size >= 2) {
        uint8_t len = data[0] & ~PHONEPAD_FLAG_SLIDER;
        bool is_slider = data[0] & PHONEPAD_FLAG_SLIDER;
        int8_t value = (int8_t)data[1];
        if (len == 0 || len > PHONEPAD_MAX_NAME || size < 2u + len) {
            return PBIO_ERROR_INVALID_ARG;
        }
        const char *name = (const char *)&data[2];
        phonepad_control_t *c = find_control(name, len);
        if (!c && num_controls < PHONEPAD_MAX_CONTROLS) {
            c = &controls[num_controls++];
            memset(c, 0, sizeof(*c));
            memcpy(c->name, name, len);
            c->name_len = len;
        }
        if (c) {
            c->is_slider = is_slider;
            set_value(c, value);
        }
        data += 2 + len;
        size -= 2 + len;
    }
    return PBIO_SUCCESS;
}

// Stock firmware stops advertising when a program starts. While a PhonePad is
// open, advertise again whenever no phone is linked.
static pbio_error_t phonepad_process_thread(pbio_os_state_t *state, void *context) {
    static pbio_os_timer_t timer;

    PBIO_OS_ASYNC_BEGIN(state);

    while (active) {
        sync_connection();
        if (pbsys_status_test(PBIO_PYBRICKS_STATUS_USER_PROGRAM_RUNNING) &&
            !pbdrv_bluetooth_host_has_link() &&
            pbdrv_bluetooth_advertising_state == PBDRV_BLUETOOTH_ADVERTISING_STATE_NONE) {
            // Busy errors are fine, we simply try again on the next round.
            pbio_bluetooth_start_advertising(true);
        }
        PBIO_OS_AWAIT_MS(state, &timer, 200);
    }

    PBIO_OS_ASYNC_END(PBIO_SUCCESS);
}

typedef struct {
    mp_obj_base_t base;
} phonepad_obj_t;

static mp_obj_t phonepad_make_new(const mp_obj_type_t *type, size_t n_args, size_t n_kw, const mp_obj_t *args) {
    mp_arg_check_num(n_args, n_kw, 0, 1, false);

    if (active) {
        mp_raise_msg(&mp_type_RuntimeError, MP_ERROR_TEXT("PhonePad already in use"));
    }

    phonepad_obj_t *self = mp_obj_malloc_with_finaliser(phonepad_obj_t, type);

    num_controls = 0;
    was_connected = false;
    keep_sliders = n_args > 0 && mp_obj_is_true(args[0]);
    active = true;
    pbsys_command_set_write_app_data_callback(handle_app_data);
    pbio_os_process_start(&phonepad_process, phonepad_process_thread, NULL);

    return MP_OBJ_FROM_PTR(self);
}

static mp_obj_t phonepad_close(mp_obj_t self_in) {
    if (active) {
        active = false;
        pbsys_command_set_write_app_data_callback(NULL);
    }
    return mp_const_none;
}
static MP_DEFINE_CONST_FUN_OBJ_1(phonepad_close_obj, phonepad_close);

static mp_obj_t phonepad_connected(mp_obj_t self_in) {
    sync_connection();
    return mp_obj_new_bool(was_connected);
}
static MP_DEFINE_CONST_FUN_OBJ_1(phonepad_connected_obj, phonepad_connected);

// Returns (value or None if the phone never sent it, presses, releases).
static mp_obj_t phonepad_get(mp_obj_t self_in, mp_obj_t name_in) {
    size_t len;
    const char *name = mp_obj_str_get_data(name_in, &len);
    sync_connection();
    phonepad_control_t *c = find_control(name, len);
    mp_obj_t items[] = {
        c ? MP_OBJ_NEW_SMALL_INT(c->value) : mp_const_none,
        MP_OBJ_NEW_SMALL_INT(c ? c->presses : 0),
        MP_OBJ_NEW_SMALL_INT(c ? c->releases : 0),
    };
    return mp_obj_new_tuple(MP_ARRAY_SIZE(items), items);
}
static MP_DEFINE_CONST_FUN_OBJ_2(phonepad_get_obj, phonepad_get);

// Plain blocking delay that behaves the same inside and outside multitask.
static mp_obj_t phonepad_sleep(mp_obj_t self_in, mp_obj_t ms_in) {
    mp_hal_delay_ms(mp_obj_get_int(ms_in));
    return mp_const_none;
}
static MP_DEFINE_CONST_FUN_OBJ_2(phonepad_sleep_obj, phonepad_sleep);

static const mp_rom_map_elem_t phonepad_locals_dict_table[] = {
    { MP_ROM_QSTR(MP_QSTR___del__),   MP_ROM_PTR(&phonepad_close_obj) },
    { MP_ROM_QSTR(MP_QSTR_close),     MP_ROM_PTR(&phonepad_close_obj) },
    { MP_ROM_QSTR(MP_QSTR_connected), MP_ROM_PTR(&phonepad_connected_obj) },
    { MP_ROM_QSTR(MP_QSTR_get),       MP_ROM_PTR(&phonepad_get_obj) },
    { MP_ROM_QSTR(MP_QSTR_sleep),     MP_ROM_PTR(&phonepad_sleep_obj) },
};
static MP_DEFINE_CONST_DICT(phonepad_locals_dict, phonepad_locals_dict_table);

MP_DEFINE_CONST_OBJ_TYPE(pb_type_iodevices_PhoneLink,
    MP_QSTR__PhoneLink,
    MP_TYPE_FLAG_NONE,
    make_new, phonepad_make_new,
    locals_dict, &phonepad_locals_dict);

#endif // PYBRICKS_PY_IODEVICES && PYBRICKS_PY_IODEVICES_PHONEPAD
