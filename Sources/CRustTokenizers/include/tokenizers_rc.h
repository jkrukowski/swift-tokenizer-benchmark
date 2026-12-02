#ifndef TOKENIZERS_RC_H
#define TOKENIZERS_RC_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

typedef struct tokenizer_rc tokenizer_rc;

typedef struct {
    const uint32_t *data;
    size_t count;
} tokenizer_rc_ids;

typedef struct {
    const uint8_t *data;
    size_t count;
} tokenizer_rc_text;

// Null means loading failed. Release a successful handle with close.
tokenizer_rc *tokenizer_rc_open(const char *path);
void tokenizer_rc_close(tokenizer_rc *tokenizer);

// On success the caller owns the returned buffer and must use the matching free function.
bool tokenizer_rc_encode(const tokenizer_rc *tokenizer, const uint8_t *text, size_t count,
                         bool add_special_tokens, tokenizer_rc_ids *out);
bool tokenizer_rc_decode(const tokenizer_rc *tokenizer, const uint32_t *ids, size_t count,
                         bool skip_special_tokens, tokenizer_rc_text *out);
void tokenizer_rc_free_ids(tokenizer_rc_ids ids);
void tokenizer_rc_free_text(tokenizer_rc_text text);

#endif
