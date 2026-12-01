/*
 * ZOD-TST-006: answers the calls the app's Swiss Ephemeris adapter makes, on
 * the host. The first argument is the data directory; each following group of
 * four is one request:
 *
 *   <ut|tt|dt> <julian day> <body> <flags>
 *
 * "ut" calls swe_calc_ut and "tt" calls swe_calc. One line per request:
 *
 *   <longitude> <speed> <returned flags>|<warning text, may be empty>
 *
 * A warning is not an exit: the adapter judges the flags and the text. A
 * negative return exits 1 with the text on stderr; a malformed argument list
 * exits 2.
 *
 * "dt" asks the delta T of the Julian day in UT (swe_deltat_ex with the flags;
 * the body is ignored) and prints
 *
 *   <delta T in seconds> 0 <flags>|
 *
 * As in tool/tt_grid.c, any warning exits 1.
 *
 * Host tool only, never part of the app; tool/horizons/swiss_host.dart
 * compiles it against the unmodified upstream sources and runs it.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "swephexp.h"

static int usage(void) {
  fprintf(stderr,
          "usage: calc_grid <data directory> (<ut|tt|dt> <jd> <body> <flags>)"
          "...\n");
  return 2;
}

int main(int argc, char **argv) {
  int i;
  if (argc < 6 || (argc - 2) % 4 != 0) {
    return usage();
  }
  swe_set_ephe_path(argv[1]);
  for (i = 2; i < argc; i += 4) {
    const char *kind = argv[i];
    double julian_day = strtod(argv[i + 1], NULL);
    int body = atoi(argv[i + 2]);
    int flags = atoi(argv[i + 3]);
    double position[6];
    char serr[AS_MAXCH];
    char *c;
    int returned;
    serr[0] = '\0';
    if (strcmp(kind, "dt") == 0) {
      double delta_t = swe_deltat_ex(julian_day, flags, serr);
      if (serr[0] != '\0') {
        fprintf(stderr, "dt JD %s: %s\n", argv[i + 1], serr);
        return 1;
      }
      printf("%.17g 0 %d|\n", delta_t * 86400.0, flags);
      continue;
    }
    if (strcmp(kind, "ut") == 0) {
      returned = swe_calc_ut(julian_day, body, flags, position, serr);
    } else if (strcmp(kind, "tt") == 0) {
      returned = swe_calc(julian_day, body, flags, position, serr);
    } else {
      return usage();
    }
    if (returned < 0) {
      fprintf(stderr, "%s JD %s body %d: %s\n", kind, argv[i + 1], body, serr);
      return 1;
    }
    for (c = serr; *c != '\0'; ++c) {
      if (*c == '\n' || *c == '\r') {
        *c = ' ';
      }
    }
    printf("%.17g %.17g %d|%s\n", position[0], position[3], returned, serr);
  }
  swe_close();
  return 0;
}
