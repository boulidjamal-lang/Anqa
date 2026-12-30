#include "config.h"
#if ARCH_AARCH64
#include "../dav1d/src/arm/64/looprestoration_common.S"
#elif defined(__ELF__)
.section .note.GNU-stack,"",%progbits
#endif
