/* ZOD-CRS-001 planning measurement (scratch): Uranus and Neptune near every
 * solar conjunction, 1900 to 2100, at one second wherever the one-minute speed
 * is low enough that a sign flip could hide between minute samples. */
#include <stdio.h>
#include <math.h>
#include "swephexp.h"
static double wrap(double d) { return fmod(d + 540.0, 360.0) - 180.0; }
static void calc(double ut, int body, double *l, double *v) {
  double xx[6]; char e[256] = "";
  int r = swe_calc_ut(ut, body, SEFLG_SWIEPH|SEFLG_SPEED, xx, e);
  if (r < 0 || (r & SEFLG_MOSEPH) || e[0]) { fprintf(stderr, "fail %s\n", e); _exit(1); }
  *l = xx[0]; *v = xx[3];
}
static void when(double jd, char *out) {
  int y, m, d; double h; swe_revjul(jd, SE_GREG_CAL, &y, &m, &d, &h);
  int s = (int)(h*3600);
  sprintf(out, "%04d-%02d-%02dT%02d:%02d:%02dZ", y, m, d, s/3600, (s/60)%60, s%60);
}
int main(int argc, char **argv) {
  swe_set_ephe_path(argv[1]);
  const double start = swe_julday(1900,1,1,0.0,SE_GREG_CAL);
  const double end = swe_julday(2101,1,1,0.0,SE_GREG_CAL);
  const int body[] = {SE_URANUS, SE_NEPTUNE};
  const char *name[] = {"uranus", "neptune"};
  const double threshold[] = {0.030, 0.008};
  for (int k = 0; k < 2; k++) {
    int b = body[k];
    long conj = 0, minutesRescanned = 0, events = 0;
    double minSpeed = 1e9;
    double ls, vs, lp, vp, prev;
    calc(start, 0, &ls, &vs); calc(start, b, &lp, &vp); prev = wrap(lp - ls);
    for (double t = start + 1; t < end; t += 1) {
      calc(t, 0, &ls, &vs); calc(t, b, &lp, &vp);
      double d = wrap(lp - ls);
      if ((d < 0) != (prev < 0) && fabs(d) < 90) {
        conj++;
        double c = t - 0.5, l0, v0, l1, v1;
        int inEvent = 0; double evStart = 0, evLonStart = 0, lo = 0, hi = 0;
        calc(c - 2160/1440.0, b, &l0, &v0);
        for (int m = -2159; m <= 2160; m++) {
          calc(c + m/1440.0, b, &l1, &v1);
          if (v0 < threshold[k] || v1 < threshold[k]) {
            minutesRescanned++;
            for (int s = 0; s <= 60; s++) {
              double tt = c + (m-1)/1440.0 + s/86400.0, l, v;
              calc(tt, b, &l, &v);
              if (v < minSpeed) minSpeed = v;
              if (v < 0 && !inEvent) { inEvent = 1; evStart = tt; evLonStart = l; lo = hi = l; }
              if (inEvent) { if (l < lo) lo = l; if (l > hi) hi = l; }
              if (v >= 0 && inEvent) {
                inEvent = 0; events++;
                char a[32]; when(evStart, a);
                double nearest = floor(l + 0.5);
                printf("%s reversal from %s duration %.0f s net %.6f\" "
                       "longitude span %.6f\" nearest whole degree %.1f\" away, lon %.8f\n",
                       name[k], a, (tt-evStart)*86400, (l-evLonStart)*3600,
                       (hi-lo)*3600, fabs(l-nearest)*3600, l);
              }
            }
          }
          l0 = l1; v0 = v1;
        }
      }
      prev = d;
    }
    printf("%s: conjunctions %ld, minutes rescanned at 1 s %ld, reversals %ld, "
           "min speed %.6f deg/day\n", name[k], conj, minutesRescanned, events, minSpeed);
    fflush(stdout);
  }
  return 0;
}
