/* ZOD-CRS-001 planning measurement (scratch): can the deflection glitch flip
 * the speed sign between hourly samples? For every planet-Sun conjunction in
 * longitude, 1900 to 2100 (found by a daily scan), rescan +-1.5 days at one
 * minute with the production flags. */
#include <stdio.h>
#include <math.h>
#include "swephexp.h"
static const char *N[] = {"sun","moon","mercury","venus","mars","jupiter",
  "saturn","uranus","neptune","pluto"};
static double wrap(double d) { return fmod(d + 540.0, 360.0) - 180.0; }
static void calc(double ut, int body, double *l, double *v) {
  double xx[6]; char e[256] = "";
  int r = swe_calc_ut(ut, body, SEFLG_SWIEPH|SEFLG_SPEED, xx, e);
  if (r < 0 || (r & SEFLG_MOSEPH) || e[0]) { fprintf(stderr, "fail %s\n", e); _exit(1); }
  *l = xx[0]; *v = xx[3];
}
int main(int argc, char **argv) {
  swe_set_ephe_path(argv[1]);
  const double start = swe_julday(1900,1,1,0.0,SE_GREG_CAL);
  const double end = swe_julday(2101,1,1,0.0,SE_GREG_CAL);
  for (int b = 2; b < 10; b++) {
    long conj = 0, direct = 0, retro = 0, flips = 0;
    double minDirectSpeed = 1e9, maxPerMinute = 0, minAt = 0;
    double ls, vs, lp, vp, prev;
    calc(start, 0, &ls, &vs); calc(start, b, &lp, &vp); prev = wrap(lp - ls);
    for (double t = start + 1; t < end; t += 1) {
      calc(t, 0, &ls, &vs); calc(t, b, &lp, &vp);
      double d = wrap(lp - ls);
      if ((d < 0) != (prev < 0) && fabs(d) < 90) {
        conj++;
        if (vp < 0) retro++; else direct++;
        double c = t - 0.5, pv = 0, l, v; int first = 1, negAtStart = 0;
        for (int m = -2160; m <= 2160; m++) {
          calc(c + m/1440.0, b, &l, &v);
          if (first) negAtStart = v < 0;
          else {
            if ((v < 0) != (pv < 0)) flips++;
            if (fabs(v - pv) > maxPerMinute) maxPerMinute = fabs(v - pv);
          }
          if (!negAtStart && v < minDirectSpeed) { minDirectSpeed = v; minAt = c + m/1440.0; }
          pv = v; first = 0;
        }
      }
      prev = d;
    }
    int y, mo, dd; double h; swe_revjul(minAt, SE_GREG_CAL, &y, &mo, &dd, &h);
    printf("%-8s conjunctions %ld (direct %ld, retrograde %ld) sign flips %ld "
           "min speed in direct windows %.6f deg/day at %04d-%02d-%02d "
           "max change per minute %.6f deg/day\n",
           N[b], conj, direct, retro, flips, minDirectSpeed, y, mo, dd, maxPerMinute);
    fflush(stdout);
  }
  return 0;
}
