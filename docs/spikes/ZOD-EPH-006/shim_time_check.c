/*
 * ZOD-EPH-006: host check of the shim's terrestrial-time path. Run by hand,
 * not part of any build or CI run (host tests never need a C toolchain); the
 * lasting gates are the device tests. From the repository root, writing the
 * program outside the repository:
 *
 *   gcc -O0 -ffp-contract=off -Inative/astronomy_c -Inative/astronomy_c/upstream \
 *       -o <scratch>/shim_time_check docs/spikes/ZOD-EPH-006/shim_time_check.c -lm
 *   <scratch>/shim_time_check
 *
 * It includes the shim, so it checks the code the build hook compiles. It
 * exits 1 at the first failure and prints "OK: <checks>" otherwise.
 */
#include <stdio.h>
#include <stdlib.h>

#include "zodiann_astronomy_shim.c"

#define SENTINEL 1234.5

/* The UT days at which the library's delta T polynomials join. */
static const double kJoinYears[] = {1900, 1920, 1941, 1961, 1986, 2005, 2050};
#define JOIN_COUNT 7

static long checks = 0;

static void require(int condition, const char* what, int body, double days)
{
    ++checks;
    if (!condition)
    {
        printf("FAIL: %s (body %d, days %.12f)\n", what, body, days);
        exit(1);
    }
}

static double join_ut(double year)
{
    return (year - 2000.0) * 365.24217 + 14.0;
}

static int near_join(double ut)
{
    int i;
    for (i = 0; i < JOIN_COUNT; ++i)
        if (fabs(ut - join_ut(kJoinYears[i])) < 1.0)
            return 1;
    return 0;
}

static double length_of(const double* v)
{
    return sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2]);
}

/* The TT entry at the TT of a library time equals the UT entry at that time,
 * for every body: the planets' light-time back-dating follows the TT. */
static void check_equivalence(void)
{
    double ut;
    for (ut = -36524.0; ut <= 36524.0; ut += 97.3)
    {
        double time[ZODIANN_TIME_STATE_LENGTH];
        int body;

        if (near_join(ut))
            continue;
        require(zodiann_test_time_for_ut(ut, time) == 0, "UT hook status", -1, ut);
        for (body = 0; body < ZODIANN_BODY_COUNT; ++body)
        {
            double a[ZODIANN_BODY_STATE_LENGTH], b[ZODIANN_BODY_STATE_LENGTH];
            double difference;
            int k;

            require(zodiann_body_state(body, ut, a) == 0, "UT entry status", body, ut);
            require(zodiann_body_state_tt(body, time[1], b) == 0,
                    "TT entry status", body, ut);
            difference = fabs(a[0] - b[0]);
            if (difference > 180.0)
                difference = 360.0 - difference;
            require(difference <= 1e-8, "longitude", body, ut);
            for (k = 0; k < 3; ++k)
            {
                require(fabs(a[1 + k] - b[1 + k]) <= 1e-9 * length_of(a + 1),
                        "position", body, ut);
                require(fabs(a[4 + k] - b[4 + k]) <= 1e-9 * length_of(a + 4),
                        "velocity", body, ut);
            }
        }
    }
}

/* Around every join, the TT values with no matching library UT included, the TT
 * path keeps exactly the TT it is given. */
static void check_exact_tt(void)
{
    const double half = 0.05 / 86400.0;
    int i;

    for (i = 0; i < JOIN_COUNT; ++i)
    {
        double u = join_ut(kJoinYears[i]);
        double center = u + Astronomy_DeltaT_EspenakMeeus(u) / 86400.0;
        double tt;

        for (tt = center - half; tt <= center + half; tt += 1e-9)
        {
            double out[ZODIANN_TIME_STATE_LENGTH];
            require(zodiann_test_time_for_tt(tt, out) == 0, "TT hook status", -1, tt);
            require(out[1] == tt, "TT kept exactly", -1, tt);
        }
    }
}

static void check_untouched(int status, const double* buffer, int length,
                            const char* what, int body)
{
    int i;
    require(status != 0, what, body, 0.0);
    for (i = 0; i < length; ++i)
        require(buffer[i] == SENTINEL, what, body, 0.0);
}

static void check_refusals(void)
{
    double state[ZODIANN_BODY_STATE_LENGTH];
    double time[ZODIANN_TIME_STATE_LENGTH];
    int i;

    for (i = 0; i < ZODIANN_BODY_STATE_LENGTH; ++i)
        state[i] = SENTINEL;
    for (i = 0; i < ZODIANN_TIME_STATE_LENGTH; ++i)
        time[i] = SENTINEL;

    check_untouched(zodiann_body_state_tt(-1, 0.0, state), state,
                    ZODIANN_BODY_STATE_LENGTH, "body -1 refused", -1);
    check_untouched(zodiann_body_state_tt(10, 0.0, state), state,
                    ZODIANN_BODY_STATE_LENGTH, "body 10 refused", 10);
    check_untouched(zodiann_body_state_tt(0, NAN, state), state,
                    ZODIANN_BODY_STATE_LENGTH, "NaN TT refused", 0);
    check_untouched(zodiann_test_time_for_tt(NAN, time), time,
                    ZODIANN_TIME_STATE_LENGTH, "NaN TT hook refused", -1);
    require(zodiann_body_state_tt(0, 0.0, NULL) != 0, "null out refused", 0, 0.0);
    require(zodiann_test_time_for_tt(0.0, NULL) != 0, "null hook out refused", -1, 0.0);
}

int main(void)
{
    check_equivalence();
    check_exact_tt();
    check_refusals();
    printf("OK: %ld checks\n", checks);
    return 0;
}
