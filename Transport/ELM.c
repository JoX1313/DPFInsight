#include "ELM.h"
#include <string.h>
#include <ctype.h>

int elm_feed(ElmFrame *f, const uint8_t *bytes, size_t count) {
    for (size_t i = 0; i < count; ++i) {
        unsigned char c = bytes[i];
        if (!c) continue;
        if (f->result) {
            if (!isspace(c) && f->result > 0) f->result = -3;
            continue;
        }
        if (c == '>') { f->result = 1; continue; }
        if (isspace(c)) {
            if (!f->count || f->bytes[f->count-1] == ' ') continue;
            c = ' ';
        }
        if (c < 32 || c > 126 || f->count >= sizeof(f->bytes)-1)
            return f->result = -1;
        f->bytes[f->count++] = (char)toupper(c);
    }
    return f->result;
}

// Export only fixed categories. Never forward the adapter's arbitrary text.
const char *elm_error_label(const ElmFrame *f) {
    if (f->result != -2) return "N/A";
    const char *labels[] = {"NO DATA", "UNABLE TO CONNECT", "BUS INIT", "CAN ERROR",
        "STOPPED", "BUFFER FULL", "BUS BUSY", "CAN FAIL", "BUS ERROR", NULL};
    for (size_t i=0;labels[i];++i) if(strstr(f->bytes,labels[i])) return labels[i];
    return "ELM ERROR";
}

const char *elm_payload(ElmFrame *f, const char *echo) {
    if (f->result != 1) return NULL;
    if (f->count && f->bytes[f->count-1]==' ') --f->count;
    f->bytes[f->count] = 0;
    const char *s = f->bytes;
    size_t len = strlen(echo);
    if (!strncmp(s,echo,len) && (s[len]==' ' || s[len]==0)) {
        s += len;
        while (*s==' ') ++s;
    }
    const char *errors[] = {"?", "ERROR", "NO DATA", "UNABLE TO CONNECT",
        "STOPPED", "BUFFER FULL", "BUS BUSY", "CAN FAIL", NULL};
    for (size_t i=0; errors[i]; ++i) {
        if (strstr(s, errors[i])) { f->result = -2; return NULL; }
    }
    // ISO/KWP initialisation may precede the first Mode 01 reply.
    if (!strcmp(echo,"0100")) {
        const char *prefix[] = {"SEARCHING...", "BUS INIT: OK", "BUS INIT:OK", NULL};
        for(int i=0;prefix[i];i++) {
            size_t size=strlen(prefix[i]);
            if(!strncmp(s,prefix[i],size)) {
                s+=size;
                while(*s==' ') ++s;
            }
        }
    }
    if (!*s) { f->result = -1; return NULL; }
    return s;
}
