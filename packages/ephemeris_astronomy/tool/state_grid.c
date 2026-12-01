/*
 * ZOD-TST-017: answers the calls the app's backup adapter makes, on the host.
 * Each group of three arguments is one request:
 *
 *   <ut|tt> <days since J2000> <shim body id>
 *
 * "ut" calls zodiann_body_state and "tt" calls zodiann_body_state_tt. One line
 * per request: the eight doubles of the shim's buffer, space separated, with a
 * NaN written as the text NaN. A non-zero shim status exits 1 with the status on
 * stderr; a malformed argument list exits 2.
 *
 * Host tool only, never part of the app: test/support/host_astronomy_source.dart
 * compiles it with the project's shim, which includes the unmodified vendored
 * source, and runs it.
 */
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "zodiann_astronomy_shim.h"

static int usage(void) {
  fprintf(stderr, "usage: state_grid (<ut|tt> <days> <body>)...\n");
  return 2;
}

int main(int argc, char **argv) {
  int i;
  if (argc < 4 || (argc - 1) % 3 != 0) {
    return usage();
  }
  for (i = 1; i < argc; i += 3) {
    const char *kind = argv[i];
    double days = strtod(argv[i + 1], NULL);
    int body = atoi(argv[i + 2]);
    double out[ZODIANN_BODY_STATE_LENGTH];
    int status;
    int j;
    if (strcmp(kind, "ut") == 0) {
      status = zodiann_body_state(body, days, out);
    } else if (strcmp(kind, "tt") == 0) {
      status = zodiann_body_state_tt(body, days, out);
    } else {
      return usage();
    }
    if (status != 0) {
      fprintf(stderr, "%s days %s body %d: status %d\n", kind, argv[i + 1],
              body, status);
      return 1;
    }
    for (j = 0; j < ZODIANN_BODY_STATE_LENGTH; ++j) {
      if (j > 0) {
        putchar(' ');
      }
      if (isnan(out[j])) {
        printf("NaN");
      } else {
        printf("%.17g", out[j]);
      }
    }
    putchar('\n');
  }
  return 0;
}
