/* ZOD-CRS-001 planning measurement (scratch).
 * 1. Every station, 1900 to 2100: distance from its longitude to the nearest
 *    whole degree.
 * 2. Full-revolution boundaries per body: a walk that restarts at every speed
 *    sign change and counts each completed 360 degrees since the restart.
 * Range 1900-01-01 to 2101-01-01 UT; the Moon also over 3660 days from
 * 2000-01-01. The lunar node is the app's mean-node formula. */
#include <stdio.h>
#include <math.h>
#include "swephexp.h"
static const char *N[] = {"sun","moon","mercury","venus","mars","jupiter",
  "saturn","uranus","neptune","pluto","node"};
static double wrap(double d) { return fmod(d + 540.0, 360.0) - 180.0; }
static double J2000;
static void calc(double ut, int b, double *l, double *v) {
  if (b == 10) {
    *l = fmod(125.04452 - 1934.136261 * (ut - J2000) / 36525.0, 360.0);
    if (*l < 0) *l += 360.0;
    *v = -1934.136261 / 36525.0;
    return;
  }
  double xx[6]; char e[256] = "";
  int r = swe_calc_ut(ut, b, SEFLG_SWIEPH|SEFLG_SPEED, xx, e);
  if (r < 0 || (r & SEFLG_MOSEPH) || e[0]) { fprintf(stderr, "fail %s\n", e); _exit(1); }
  *l = xx[0]; *v = xx[3];
}
static void walk(int b, double from, double to, double h, const char *what) {
  double l0, v0, l1, v1, travel = 0, closest = 1e18, closestAt = 0;
  long revolutions = 0, stations = 0;
  calc(from, b, &l0, &v0);
  for (double t = from; t < to - 1e-9;) {
    double next = t + h > to ? to : t + h;
    calc(next, b, &l1, &v1);
    if ((v0 < 0) != (v1 < 0)) {
      double lo = t, hi = next, lm, vm;
      for (int i = 0; i < 40; i++) {
        double m = (lo + hi) / 2; calc(m, b, &lm, &vm);
        if ((vm < 0) == (v0 < 0)) lo = m; else hi = m;
      }
      calc(hi, b, &lm, &vm);
      double dist = fabs(lm - floor(lm + 0.5)) * 3600;
      if (dist < closest) { closest = dist; closestAt = hi; }
      stations++;
      travel = fabs(wrap(l1 - lm));
    } else {
      travel += (v1 < 0 ? -1 : 1) * wrap(l1 - l0);
      if (travel >= 360) { revolutions++; travel -= 360; }
    }
    l0 = l1; v0 = v1; t = next;
  }
  int y, m, d; double hr;
  printf("%-8s %s stations %ld revolution boundaries %ld travel in last segment %.3f deg",
         N[b], what, stations, revolutions, travel);
  if (stations) {
    swe_revjul(closestAt, SE_GREG_CAL, &y, &m, &d, &hr);
    printf(" closest station to a whole degree %.4f\" on %04d-%02d-%02d", closest, y, m, d);
  }
  printf("\n"); fflush(stdout);
}
int main(int argc, char **argv) {
  swe_set_ephe_path(argv[1]);
  J2000 = swe_julday(2000,1,1,12.0,SE_GREG_CAL);
  double from = swe_julday(1900,1,1,0.0,SE_GREG_CAL);
  double to = swe_julday(2101,1,1,0.0,SE_GREG_CAL);
  for (int b = 0; b < 11; b++) walk(b, from, to, b == 1 ? 1.0/24 : 0.25, "1900-2100");
  double m0 = swe_julday(2000,1,1,0.0,SE_GREG_CAL);
  walk(1, m0, m0 + 3660, 1.0/24, "3660 days from 2000-01-01");
  return 0;
}
