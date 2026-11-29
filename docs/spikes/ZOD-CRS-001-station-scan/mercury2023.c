/* ZOD-CRS-001 planning measurement (scratch): the 2023 Mercury retrograde at
 * the app's TT (UTC + 37 s + 32.184 s), production flags. */
#include <stdio.h>
#include <math.h>
#include "swephexp.h"
static void calc(double jdUtc, double *l, double *v) {
  double xx[6]; char e[256] = "";
  swe_calc(jdUtc + 69.184/86400.0, 2, SEFLG_SWIEPH|SEFLG_SPEED, xx, e);
  *l = xx[0]; *v = xx[3];
}
static void print(const char *what, double jd, double l) {
  int y, m, d; double h;
  swe_revjul(jd, SE_GREG_CAL, &y, &m, &d, &h);
  int s = (int)llround(h*3600);
  printf("%s %04d-%02d-%02dT%02d:%02d:%02dZ lon %.8f\n", what, y, m, d,
         s/3600, (s/60)%60, s%60, l);
}
int main(int argc, char **argv) {
  swe_set_ephe_path(argv[1]);
  double a = swe_julday(2023,3,25,0,SE_GREG_CAL), b = swe_julday(2023,6,10,0,SE_GREG_CAL);
  double h = 1.0/1440.0, l0, v0, l, v;
  calc(a, &l0, &v0); print("start", a, l0);
  int crossings[360] = {0};
  for (double t = a + h; t <= b + h/2; t += h) {
    calc(t, &l, &v);
    if ((v < 0) != (v0 < 0)) {
      double lo = t - h, hi = t, lm, vm;
      for (int i = 0; i < 40; i++) { double m = (lo+hi)/2; calc(m,&lm,&vm);
        if ((vm<0)==(v0<0)) lo = m; else hi = m; }
      calc(hi,&lm,&vm); print("station", hi, lm);
    }
    if (floor(l) != floor(l0)) {
      int deg = (int)floor(l > l0 ? l : l0);
      crossings[deg]++;
      if (deg >= 38 && deg <= 42) { printf("cross %d ", deg); print(v<0?"R":"D", t, l); }
    }
    l0 = l; v0 = v;
  }
  calc(b, &l, &v); print("end", b, l);
  printf("degrees crossed three times:");
  for (int d = 0; d < 360; d++) if (crossings[d] == 3) printf(" %d", d);
  printf("\n");
  return 0;
}
