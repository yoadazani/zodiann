/* ZOD-CRS-001 planning measurement (scratch): the Neptune speed sign flip near
 * conjunction. Locate the negative stretch at 1 s resolution and compare the
 * reported speed with the longitude itself (one-hour central differences and
 * net motion across the stretch), with and without deflection. */
#include <stdio.h>
#include <math.h>
#include "swephexp.h"
static void calc(double ut, int flags, double *l, double *v) {
  double xx[6]; char e[256] = "";
  swe_calc_ut(ut, SE_NEPTUNE, flags, xx, e);
  *l = xx[0]; *v = xx[3];
}
static void when(double jd) {
  int y, m, d; double h; swe_revjul(jd, SE_GREG_CAL, &y, &m, &d, &h);
  int s = (int)(h*3600);
  printf("%04d-%02d-%02dT%02d:%02d:%02dZ", y, m, d, s/3600, (s/60)%60, s%60);
}
int main(int argc, char **argv) {
  swe_set_ephe_path(argv[1]);
  int F = SEFLG_SWIEPH | SEFLG_SPEED;
  double a = swe_julday(1920,8,1,0,SE_GREG_CAL), b = swe_julday(1920,8,6,0,SE_GREG_CAL);
  double s = 1.0/86400.0, l, v, pv = 1, first = 0, last = 0, minv = 1e9, minat = 0;
  int flips = 0, nonMonoSeconds = 0; double pl = 0; int have = 0;
  for (double t = a; t <= b; t += s) {
    calc(t, F, &l, &v);
    if (have && l < pl) nonMonoSeconds++;
    if (have && (v < 0) != (pv < 0)) { flips++; if (!first) first = t; last = t;
      printf("flip at "); when(t); printf(" lon %.10f\n", l); }
    if (v < minv) { minv = v; minat = t; }
    pv = v; pl = l; have = 1;
  }
  printf("flips %d, min speed %.6f at ", flips, minv); when(minat);
  printf("\nnegative stretch %.1f minutes\n", (last-first)*1440);
  printf("seconds where the longitude itself decreased: %d\n", nonMonoSeconds);
  double l1, v1, l2, v2;
  calc(first, F, &l1, &v1); calc(last, F, &l2, &v2);
  printf("net longitude change across the stretch: %.6f arcsec\n", (l2-l1)*3600);
  printf("hour  reported(default)  fd(default)  reported(NOGDEFL)\n");
  for (int h = -6; h <= 6; h++) {
    double t = minat + h/24.0, lm, lp, vv, vn, ln;
    calc(t - 1.0/1440, F, &lm, &vv); calc(t + 1.0/1440, F, &lp, &vv);
    calc(t, F, &l, &v); calc(t, F|SEFLG_NOGDEFL, &ln, &vn);
    printf("%3d  %.6f  %.6f  %.6f\n", h, v, (lp-lm)/(2.0/1440), vn);
  }
  double xs[6], xn[6]; char e[256] = "";
  swe_calc_ut(minat, SE_SUN, F, xs, e); swe_calc_ut(minat, SE_NEPTUNE, F, xn, e);
  printf("separation from the Sun at the minimum: lon %.4f deg, lat %.4f deg\n",
         xn[0]-xs[0], xn[1]-xs[1]);
  return 0;
}
