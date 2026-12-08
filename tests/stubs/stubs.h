// Minimal stand-ins so the firmware C file can be compiled and tested on a PC.
#pragma once
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <string.h>
typedef enum { PBIO_SUCCESS, PBIO_ERROR_INVALID_ARG, PBIO_ERROR_AGAIN } pbio_error_t;
typedef int pbio_os_state_t;
typedef struct { int unused; } pbio_os_timer_t;
typedef struct { int unused; } pbio_os_process_t;
#define PBIO_OS_ASYNC_BEGIN(s) (void)(s)
#define PBIO_OS_ASYNC_END(e) return (e)
#define PBIO_OS_AWAIT_MS(s, t, ms) do { (void)(t); return PBIO_ERROR_AGAIN; } while (0)
static bool stub_connected;
static inline bool pbdrv_bluetooth_host_is_connected(void) { return stub_connected; }
static inline bool pbdrv_bluetooth_host_has_link(void) { return stub_connected; }
#define PBDRV_BLUETOOTH_ADVERTISING_STATE_NONE 0
static int pbdrv_bluetooth_advertising_state;
static int stub_advertise_calls;
static inline void pbio_bluetooth_start_advertising(bool on) { stub_advertise_calls += on; }
static inline void pbio_os_process_start(pbio_os_process_t *p, void *f, void *c) { (void)p; (void)f; (void)c; }
static inline void pbsys_command_set_write_app_data_callback(void *f) { (void)f; }
#define PBIO_PYBRICKS_STATUS_USER_PROGRAM_RUNNING 0
static inline bool pbsys_status_test(int f) { (void)f; return true; }
typedef long mp_obj_t;
typedef struct { int unused; } mp_obj_type_t;
typedef struct { const mp_obj_type_t *type; } mp_obj_base_t;
typedef struct { int key, value; } mp_rom_map_elem_t;
#define mp_const_none (0L)
#define MP_OBJ_NEW_SMALL_INT(x) ((long)(x))
#define MP_OBJ_FROM_PTR(p) ((long)(p))
#define MP_ARRAY_SIZE(a) (sizeof(a) / sizeof((a)[0]))
#define MP_ERROR_TEXT(x) x
#define mp_raise_msg(t, m) do { } while (0)
#define mp_arg_check_num(a, b, c, d, e) (void)0
#define mp_obj_malloc_with_finaliser(t, ty) (&(t) { { ty } })
static inline bool mp_obj_is_true(mp_obj_t o) { return o; }
static inline mp_obj_t mp_obj_new_bool(bool b) { return b; }
static inline const char *mp_obj_str_get_data(mp_obj_t o, size_t *len) { *len = strlen((char *)o); return (char *)o; }
static inline mp_obj_t mp_obj_new_tuple(size_t n, const mp_obj_t *i) { (void)n; return i[0]; }
static inline int mp_obj_get_int(mp_obj_t o) { return o; }
static inline void mp_hal_delay_ms(int ms) { (void)ms; }
#define MP_DEFINE_CONST_FUN_OBJ_1(n, f) const void *n = (void *)f
#define MP_DEFINE_CONST_FUN_OBJ_2(n, f) const void *n = (void *)f
#define MP_DEFINE_CONST_DICT(n, t) const int n = 0
#define MP_ROM_QSTR(q) 0
#define MP_ROM_PTR(p) 0
#define MP_DEFINE_CONST_OBJ_TYPE(n, ...) const mp_obj_type_t n = { 0 }
static mp_obj_type_t mp_type_RuntimeError;
