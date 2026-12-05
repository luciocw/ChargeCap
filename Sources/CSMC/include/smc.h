#ifndef CSMC_SMC_H
#define CSMC_SMC_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Resultado das operações na SMC (System Management Controller).
typedef enum {
    SMC_RESULT_OK = 0,
    SMC_RESULT_SERVICE_NOT_FOUND = 1,
    SMC_RESULT_OPEN_FAILED = 2,
    SMC_RESULT_CALL_FAILED = 3,
    SMC_RESULT_KEY_NOT_FOUND = 4,
    SMC_RESULT_SIZE_MISMATCH = 5,
    SMC_RESULT_UNSUPPORTED_PLATFORM = 6
} smc_result_t;

/// Abre uma conexão com o driver AppleSMC.
smc_result_t smc_open(uint32_t *out_connection);

/// Fecha a conexão aberta por `smc_open`.
void smc_close(uint32_t connection);

/// Lê uma chave de 4 caracteres (ex.: "BCLM"). Grava até `capacity` bytes em `out_bytes`.
smc_result_t smc_read_key(
    uint32_t connection,
    const char *key,
    uint8_t *out_bytes,
    uint32_t capacity,
    uint32_t *out_size
);

/// Grava uma chave. `size` precisa ser igual ao tamanho da chave na SMC. Exige root.
smc_result_t smc_write_key(
    uint32_t connection,
    const char *key,
    const uint8_t *bytes,
    uint32_t size
);

#ifdef __cplusplus
}
#endif

#endif
