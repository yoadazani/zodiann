/* ZOD-CRS-001 planning measurement (scratch): every TT step of the app's time
 * conversion (1972-01-01 and the 27 later leap seconds). Longitude one
 * microsecond before the step and at it, production flags, and whether the jump
 * contains a whole degree. */
#include <stdio.h>
#include <math.h>
#include "swephexp.h"
static const int STEP[][3] = {
 {1972,1,10},{1972,7,11},{1973,1,12},{1974,1,13},{1975,1,14},{1976,1,15},
 {1977,1,16},{1978,1,17},{1979,1,18},{1980,1,19},{1981,7,20},{1982,7,21},
 {1983,7,22},{1985,7,23},{1988,1,24},{1990,1,25},{1991,1,26},{1992,7,27},
 {1993,7,28},{1994,7,29},{1996,1,30},{1997,7,31},{1999,1,32},{2006,1,33},
 {2009,1,34},{2012,7,35},{2015,7,36},{2017,1,37}};
static const char *N[] = {"sun","moon","mercury","venus","mars","jupiter",
  "saturn","uranus","neptune","pluto"};
static double wrap(double d) { return fmod(d + 540.0, 360.0) - 180.0; }
int main(int argc, char **argv) {
  swe_set_ephe_path(argv[1]);
  int contained = 0; double closest = 1e9; char closestWhat[128] = "";
  double maxJump[10] = {0};
  for (int s = 0; s < 28; s++) {
    double jd = swe_julday(STEP[s][0], STEP[s][1], 1, 0.0, SE_GREG_CAL);
    for (int b = 0; b < 10; b++) {
      double a[6], c[6]; char e[256] = "";
      if (s == 0) {
        swe_calc_ut(jd - 1e-6/86400.0, b, SEFLG_SWIEPH|SEFLG_SPEED, a, e);
      } else {
        swe_calc(jd - 1e-6/86400.0 + (STEP[s-1][2] + 32.184)/86400.0, b,
                 SEFLG_SWIEPH|SEFLG_SPEED, a, e);
      }
      if (e[0]) { printf("error %s\n", e); return 1; }
      swe_calc(jd + (STEP[s][2] + 32.184)/86400.0, b, SEFLG_SWIEPH|SEFLG_SPEED, c, e);
      double jump = wrap(c[0] - a[0]);
      if (fabs(jump)*3600 > fabs(maxJump[b])) maxJump[b] = jump*3600;
      double nearest = floor(c[0] + 0.5);
      double da = wrap(a[0] - nearest), dc = wrap(c[0] - nearest);
      if (da * dc <= 0) contained++;
      double dist = fmin(fabs(da), fabs(dc)) * 3600;
      if (dist < closest) {
        closest = dist;
        snprintf(closestWhat, sizeof closestWhat, "%s %04d-%02d-01 jump %.5f\"",
                 N[b], STEP[s][0], STEP[s][1], jump*3600);
      }
    }
  }
  printf("steps 28, bodies 10, jumps containing a whole degree: %d\n", contained);
  printf("closest approach to a whole degree: %.3f\" (%s)\n", closest, closestWhat);
  for (int b = 0; b < 10; b++) printf("max |jump| %-8s %.5f\"\n", N[b], fabs(maxJump[b]));
  return 0;
}
