/* ZOD-CRS-001 planning measurement (scratch). Hourly scan of Swiss longitude
 * speed, 1900-01-01 to 2101-01-01 UT, data-file mode, production flags
 * (SWIEPH|SPEED) and, for comparison, with NOGDEFL. */
#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include "swephexp.h"

static const char *N[] = {"sun","moon","mercury","venus","mars","jupiter",
  "saturn","uranus","neptune","pluto"};

static void calc(double ut, int body, int flags, double *l, double *v) {
  double xx[6]; char err[256] = "";
  int r = swe_calc_ut(ut, body, flags, xx, err);
  if (r < 0 || (r & SEFLG_MOSEPH) || err[0]) {
    fprintf(stderr, "calc fail body %d ut %f: %d %s\n", body, ut, r, err);
    exit(1);
  }
  *l = xx[0]; *v = xx[3];
}
static double wrap(double d) { d = fmod(d + 540.0, 360.0) - 180.0; return d; }

int main(int argc, char **argv) {
  swe_set_ephe_path(argv[1]);
  const double start = swe_julday(1900,1,1,0.0,SE_GREG_CAL);
  const double end = swe_julday(2101,1,1,0.0,SE_GREG_CAL);
  const double h = 1.0/24.0;
  const long n = (long)llround((end-start)/h);
  for (int set = 0; set < 2; set++) {
    int flags = SEFLG_SWIEPH | SEFLG_SPEED | (set ? SEFLG_NOGDEFL : 0);
    printf("== %s\n", set ? "NOGDEFL" : "PRODUCTION (SWIEPH|SPEED)");
    for (int b = 0; b < 10; b++) {
      double vmax = 0, vmin = 1e9, amax = 0, minGap = 1e9, lastSt = -1e9;
      double maxStep = 0, minAbsSameSignDip = 1e9;
      long changes = 0, nonMono = 0; double worstNonMono = 0;
      /* acceleration near zero speed, thresholds as fraction of body vmax */
      double nearA02 = 0, nearA10 = 0;
      static const double VREF[] = {1.03,15.5,2.3,1.3,0.8,0.25,0.14,0.065,0.042,0.045};
      double l0, v0, l1, v1, prevV = 0; int have = 0;
      static double st[4000]; int nst = 0;
      calc(start, b, flags, &l0, &v0);
      for (long i = 1; i <= n; i++) {
        double t = start + i*h;
        calc(t, b, flags, &l1, &v1);
        if (fabs(v1) > vmax) vmax = fabs(v1);
        if (v1 < vmin) vmin = v1;
        double a = fabs(v1 - v0) / h;
        if (a > amax) amax = a;
        if (fabs(v0) < 0.10*VREF[b] && fabs(v1) < 0.10*VREF[b] && a > nearA10) nearA10 = a;
        if (fabs(v0) < 0.02*VREF[b] && fabs(v1) < 0.02*VREF[b] && a > nearA02) nearA02 = a;
        double d = wrap(l1 - l0);
        if (fabs(d) > maxStep) maxStep = fabs(d);
        if ((v0 < 0) == (v1 < 0)) {
          if ((v0 < 0 && d > 0) || (v0 >= 0 && d < 0)) {
            nonMono++; if (fabs(d) > worstNonMono) worstNonMono = fabs(d);
          }
        } else {
          changes++;
          double tc = t - h/2;
          if (tc - lastSt < minGap) minGap = tc - lastSt;
          lastSt = tc;
          if (nst < 4000) st[nst++] = t - h;
        }
        /* a local minimum of |v| that does not change sign */
        if (have && (prevV<0)==(v0<0) && (v0<0)==(v1<0) &&
            fabs(v0) < fabs(prevV) && fabs(v0) < fabs(v1) &&
            fabs(v0) < minAbsSameSignDip) minAbsSameSignDip = fabs(v0);
        prevV = v0; have = 1; l0 = l1; v0 = v1;
      }
      /* each station: 1-minute speed sign changes within +-2 days, and the
       * longitude gap between the speed zero and the true extremum */
      int multi = 0; double worstExtArcsec = 0;
      for (int k = 0; k < nst; k++) {
        double lo = st[k], hi = st[k] + h, la, va, lb, vb;
        calc(lo, b, flags, &la, &va);
        int neg = va < 0;
        for (int it = 0; it < 40; it++) {
          double m = (lo+hi)/2; calc(m, b, flags, &lb, &vb);
          if ((vb < 0) == neg) lo = m; else hi = m;
        }
        double tz = hi, lz, vz; calc(tz, b, flags, &lz, &vz);
        int count = 0; double pv; int first = 1; double ext = 0;
        for (int m = -2880; m <= 2880; m++) {
          double t = tz + m/1440.0, l, v; calc(t, b, flags, &l, &v);
          if (!first && (v<0) != (pv<0)) count++;
          pv = v; first = 0;
          if (abs(m) <= 1440) {
            double d = wrap(l - lz);
            /* direct before (neg==0): station is a maximum */
            double over = neg ? -d : d;
            if (over > ext) ext = over;
          }
        }
        if (count != 1) multi++;
        if (ext*3600 > worstExtArcsec) worstExtArcsec = ext*3600;
      }
      printf("%-8s vmax %.5f vmin %.5f amax %.5g nearA10 %.5g nearA02 %.5g "
             "changes %ld minGapDays %.2f maxHourStep %.4f nonMono %ld (%.3g\") "
             "dipNoCross %.3g multiStations %d extremumGap %.3g\"\n",
             N[b], vmax, vmin, amax, nearA10, nearA02, changes,
             changes>1?minGap:-1, maxStep, nonMono, worstNonMono*3600,
             minAbsSameSignDip, multi, worstExtArcsec);
      fflush(stdout);
    }
  }
  return 0;
}
