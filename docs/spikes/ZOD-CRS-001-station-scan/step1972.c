/* ZOD-CRS-001 planning measurement (scratch): the 1972-01-01 TT step. */
#include <stdio.h>
#include <math.h>
#include "swephexp.h"
int main(int argc, char **argv) {
  swe_set_ephe_path(argv[1]);
  double jd = swe_julday(1972,1,1,0.0,SE_GREG_CAL);
  double before = jd - 1e-6/86400.0;
  for (int b = 0; b < 10; b++) {
    double a[6], c[6]; char e[256] = "";
    swe_calc_ut(before, b, SEFLG_SWIEPH|SEFLG_SPEED, a, e);
    double dt = swe_deltat_ex(before, SEFLG_SWIEPH, e) * 86400.0;
    swe_calc(jd + 42.184/86400.0, b, SEFLG_SWIEPH|SEFLG_SPEED, c, e);
    double jump = (c[0]-a[0])*3600.0;
    double nearest = floor(c[0]+0.5);
    printf("body %d before %.10f after %.10f jump %.5f\" speed %.4f nearestDegreeDist %.1f\" deltaT %.4f s\n",
      b, a[0], c[0], jump, c[3], (c[0]-nearest)*3600.0, dt);
  }
  return 0;
}
