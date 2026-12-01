/*
 * ZOD-EPH-006 measurement (not part of any build): how far the two position
 * sources' delta T models are apart before 1972, where each source applies its
 * own library's. It samples every six hours from 1899-12-31T12:00 to
 * 1972-01-01 (UT) and prints the largest signed difference
 * delta T(Espenak-Meeus, astronomy-engine) - delta T(Swiss Ephemeris), its
 * date, the root mean square, and both values one microsecond before 1972
 * beside the TT - UTC the leap-second table starts with.
 *
 * Swiss: swe_deltat_ex(jd_ut, SEFLG_SWIEPH) with the packaged data files set
 * (the tidal acceleration, and so delta T, depends on the ephemeris in use).
 * Both libraries are the vendored sources already in the repository; this only
 * links them in a scratch build. From the repository root:
 *
 *   U=native/swisseph/upstream
 *   gcc -O1 -I$U -Inative/astronomy_c/upstream -o <scratch>/measure_time_gap \
 *       docs/spikes/ZOD-EPH-006/measure_time_gap.c \
 *       native/astronomy_c/upstream/astronomy.c $U/swedate.c $U/swehouse.c \
 *       $U/swejpl.c $U/swemmoon.c $U/swemplan.c $U/sweph.c $U/swephlib.c \
 *       $U/swecl.c $U/swehel.c -lm
 *   <scratch>/measure_time_gap packages/ephemeris_swiss/assets/ephe
 */
#include <math.h>
#include <stdio.h>

#include "astronomy.h"
#include "swephexp.h"

#define J2000 2451545.0

static double swiss_delta_t(double ut_days)
{
    char serr[AS_MAXCH];
    return swe_deltat_ex(J2000 + ut_days, SEFLG_SWIEPH, serr) * 86400.0;
}

static double days_of(int year, int month, int day, double hour)
{
    return swe_julday(year, month, day, hour, SE_GREG_CAL) - J2000;
}

int main(int argc, char** argv)
{
    double start, end, ut, worst = 0.0, worst_at = 0.0, squares = 0.0, last;
    long samples = 0;
    int year, month, day;
    double hour;

    if (argc != 2)
    {
        fprintf(stderr, "usage: measure_time_gap <ephemeris data directory>\n");
        return 2;
    }
    swe_set_ephe_path(argv[1]);
    start = days_of(1899, 12, 31, 12.0);
    end = days_of(1972, 1, 1, 0.0);
    for (ut = start; ut < end; ut += 0.25)
    {
        double d = Astronomy_DeltaT_EspenakMeeus(ut) - swiss_delta_t(ut);
        if (fabs(d) > fabs(worst))
        {
            worst = d;
            worst_at = ut;
        }
        squares += d * d;
        ++samples;
    }
    swe_revjul(J2000 + worst_at, SE_GREG_CAL, &year, &month, &day, &hour);
    printf("samples: %ld, every 6 hours\n", samples);
    printf("largest delta T difference, Espenak-Meeus - Swiss: %.4f s at "
           "%04d-%02d-%02d %02.0f:00 UT\n",
           worst, year, month, day, hour);
    printf("root mean square: %.4f s\n", sqrt(squares / samples));
    last = end - 1e-6 / 86400.0;
    printf("one microsecond before 1972: Espenak-Meeus %.4f s, Swiss %.4f s; "
           "the leap-second table starts at TT - UTC = 42.184 s\n",
           Astronomy_DeltaT_EspenakMeeus(last), swiss_delta_t(last));
    swe_close();
    return 0;
}
