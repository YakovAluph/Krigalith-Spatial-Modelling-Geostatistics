/* A read-only Windows counter reader. The parent opens one process while
   the meter is visible. Each line on stdin requests one sample. Closing
   the pipe ends the reader even if the parent exits unexpectedly.
   The only output is 0..100, or -1 when Windows has no usable reading. */
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <pdh.h>
#include <pdhmsg.h>
#include <stdio.h>
#include <stdlib.h>
#include "gpu-engine.h"

static int sample(PDH_HCOUNTER counter) {
    DWORD bytes = 0, count = 0;
    PDH_STATUS status = PdhGetFormattedCounterArrayW(counter, PDH_FMT_DOUBLE, &bytes, &count, NULL);
    if ((DWORD)status != PDH_MORE_DATA || !bytes || bytes > 32u*1024u*1024u) return -1;
    PDH_FMT_COUNTERVALUE_ITEM_W *rows = malloc(bytes);
    if (!rows) return -1;
    status = PdhGetFormattedCounterArrayW(counter, PDH_FMT_DOUBLE, &bytes, &count, rows);
    int result = -1;
    if (status == ERROR_SUCCESS && count) {
        Engine *engines = calloc(count, sizeof(*engines));
        if (engines) {
            size_t n = 0;
            for (DWORD i = 0; i < count; ++i) {
                PDH_FMT_COUNTERVALUE value = rows[i].FmtValue;
                if (value.CStatus == PDH_CSTATUS_VALID_DATA || value.CStatus == PDH_CSTATUS_NEW_DATA)
                    add_engine(engines, &n, count, rows[i].szName, value.doubleValue);
            }
            result = busiest(engines, n);
            free(engines);
        }
    }
    free(rows);
    return result;
}

int main(void) {
    PDH_HQUERY query = NULL;
    PDH_HCOUNTER counter = NULL;
    if (PdhOpenQueryW(NULL, 0, &query) != ERROR_SUCCESS) return 1;
    if (PdhAddEnglishCounterW(query, L"\\GPU Engine(*)\\Utilization Percentage", 0, &counter) != ERROR_SUCCESS) {
        PdhCloseQuery(query);
        return 2;
    }
    PdhCollectQueryData(query); /* Rate counters need two observations. */
    char line[8];
    while (fgets(line, sizeof line, stdin)) {
        int percent = PdhCollectQueryData(query) == ERROR_SUCCESS ? sample(counter) : -1;
        if (printf("%d\n", percent) < 0 || fflush(stdout)) break;
    }
    PdhCloseQuery(query);
    return 0;
}
