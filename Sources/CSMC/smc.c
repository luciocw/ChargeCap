#include "smc.h"

#ifdef __APPLE__

#include <IOKit/IOKitLib.h>
#include <mach/mach.h>
#include <string.h>

// Protocolo do driver AppleSMC (mesmo usado por smcFanControl, AlDente e outros).
#define SMC_KERNEL_INDEX 2
#define SMC_CMD_READ_BYTES 5
#define SMC_CMD_WRITE_BYTES 6
#define SMC_CMD_READ_KEYINFO 9
#define SMC_MAX_BYTES 32

typedef struct {
    char major;
    char minor;
    char build;
    char reserved[1];
    uint16_t release;
} smc_version_t;

typedef struct {
    uint16_t version;
    uint16_t length;
    uint32_t cpu_p_limit;
    uint32_t gpu_p_limit;
    uint32_t mem_p_limit;
} smc_p_limit_data_t;

typedef struct {
    uint32_t data_size;
    uint32_t data_type;
    char data_attributes;
} smc_key_info_t;

typedef struct {
    uint32_t key;
    smc_version_t version;
    smc_p_limit_data_t p_limit_data;
    smc_key_info_t key_info;
    char result;
    char status;
    char data8;
    uint32_t data32;
    uint8_t bytes[SMC_MAX_BYTES];
} smc_key_data_t;

// O driver espera exatamente 80 bytes; se o layout mudar, a compilação falha.
_Static_assert(sizeof(smc_key_data_t) == 80, "smc_key_data_t precisa ter 80 bytes");

static int smc_key_is_valid(const char *key) {
    return key != NULL && strlen(key) == 4;
}

static uint32_t smc_encode_key(const char *key) {
    return ((uint32_t)(uint8_t)key[0] << 24)
         | ((uint32_t)(uint8_t)key[1] << 16)
         | ((uint32_t)(uint8_t)key[2] << 8)
         | (uint32_t)(uint8_t)key[3];
}

static kern_return_t smc_call(io_connect_t connection, const smc_key_data_t *input, smc_key_data_t *output) {
    size_t output_size = sizeof(smc_key_data_t);
    return IOConnectCallStructMethod(
        connection,
        SMC_KERNEL_INDEX,
        input,
        sizeof(smc_key_data_t),
        output,
        &output_size
    );
}

static smc_result_t smc_get_key_info(io_connect_t connection, uint32_t key, smc_key_info_t *out_info) {
    smc_key_data_t input;
    smc_key_data_t output;
    memset(&input, 0, sizeof(input));
    memset(&output, 0, sizeof(output));

    input.key = key;
    input.data8 = SMC_CMD_READ_KEYINFO;

    if (smc_call(connection, &input, &output) != KERN_SUCCESS) {
        return SMC_RESULT_CALL_FAILED;
    }
    if (output.result != 0) {
        return SMC_RESULT_KEY_NOT_FOUND;
    }
    *out_info = output.key_info;
    return SMC_RESULT_OK;
}

smc_result_t smc_open(uint32_t *out_connection) {
    io_service_t service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"));
    if (service == IO_OBJECT_NULL) {
        return SMC_RESULT_SERVICE_NOT_FOUND;
    }

    io_connect_t connection = IO_OBJECT_NULL;
    kern_return_t status = IOServiceOpen(service, mach_task_self(), 0, &connection);
    IOObjectRelease(service);

    if (status != KERN_SUCCESS) {
        return SMC_RESULT_OPEN_FAILED;
    }
    *out_connection = connection;
    return SMC_RESULT_OK;
}

void smc_close(uint32_t connection) {
    IOServiceClose(connection);
}

smc_result_t smc_read_key(
    uint32_t connection,
    const char *key,
    uint8_t *out_bytes,
    uint32_t capacity,
    uint32_t *out_size
) {
    if (!smc_key_is_valid(key)) {
        return SMC_RESULT_KEY_NOT_FOUND;
    }
    uint32_t encoded = smc_encode_key(key);

    smc_key_info_t info;
    smc_result_t info_result = smc_get_key_info(connection, encoded, &info);
    if (info_result != SMC_RESULT_OK) {
        return info_result;
    }
    if (info.data_size > SMC_MAX_BYTES || info.data_size > capacity) {
        return SMC_RESULT_SIZE_MISMATCH;
    }

    smc_key_data_t input;
    smc_key_data_t output;
    memset(&input, 0, sizeof(input));
    memset(&output, 0, sizeof(output));

    input.key = encoded;
    input.key_info.data_size = info.data_size;
    input.data8 = SMC_CMD_READ_BYTES;

    if (smc_call(connection, &input, &output) != KERN_SUCCESS || output.result != 0) {
        return SMC_RESULT_CALL_FAILED;
    }

    memcpy(out_bytes, output.bytes, info.data_size);
    *out_size = info.data_size;
    return SMC_RESULT_OK;
}

smc_result_t smc_write_key(
    uint32_t connection,
    const char *key,
    const uint8_t *bytes,
    uint32_t size
) {
    if (!smc_key_is_valid(key)) {
        return SMC_RESULT_KEY_NOT_FOUND;
    }
    uint32_t encoded = smc_encode_key(key);

    smc_key_info_t info;
    smc_result_t info_result = smc_get_key_info(connection, encoded, &info);
    if (info_result != SMC_RESULT_OK) {
        return info_result;
    }
    if (info.data_size != size || size > SMC_MAX_BYTES) {
        return SMC_RESULT_SIZE_MISMATCH;
    }

    smc_key_data_t input;
    smc_key_data_t output;
    memset(&input, 0, sizeof(input));
    memset(&output, 0, sizeof(output));

    input.key = encoded;
    input.data8 = SMC_CMD_WRITE_BYTES;
    input.key_info.data_size = size;
    memcpy(input.bytes, bytes, size);

    if (smc_call(connection, &input, &output) != KERN_SUCCESS || output.result != 0) {
        return SMC_RESULT_CALL_FAILED;
    }
    return SMC_RESULT_OK;
}

#else

// Fora do macOS não há SMC. Mantém o pacote compilável (ex.: para rodar os testes da lógica).
smc_result_t smc_open(uint32_t *out_connection) {
    (void)out_connection;
    return SMC_RESULT_UNSUPPORTED_PLATFORM;
}

void smc_close(uint32_t connection) {
    (void)connection;
}

smc_result_t smc_read_key(uint32_t connection, const char *key, uint8_t *out_bytes, uint32_t capacity, uint32_t *out_size) {
    (void)connection; (void)key; (void)out_bytes; (void)capacity; (void)out_size;
    return SMC_RESULT_UNSUPPORTED_PLATFORM;
}

smc_result_t smc_write_key(uint32_t connection, const char *key, const uint8_t *bytes, uint32_t size) {
    (void)connection; (void)key; (void)bytes; (void)size;
    return SMC_RESULT_UNSUPPORTED_PLATFORM;
}

#endif
