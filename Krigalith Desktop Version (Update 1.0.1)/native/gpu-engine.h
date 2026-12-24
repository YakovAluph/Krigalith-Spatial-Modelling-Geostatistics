#ifndef KRIGALITH_ENGINE_H
#define KRIGALITH_ENGINE_H
#include <stddef.h>
#include <wchar.h>

/* Each GPU Engine instance is per process. Add processes on the same
   physical engine, then choose the busiest engine across all adapters.
   Do not add independent engines or multiple adapters together. */
typedef struct { const wchar_t *id; double percent; } Engine;
static int add_engine(Engine *groups, size_t *count, size_t capacity,
                      const wchar_t *instance, double percent) {
    if (!instance || !(percent >= 0 && percent <= 100)) return 0;
    const wchar_t *key = wcsstr(instance, L"luid_");
    if (!key || !wcsstr(key, L"_phys_") || !wcsstr(key, L"_eng_")) return 0;
    size_t i = 0;
    while (i < *count && wcscmp(key, groups[i].id) != 0) i++;
    if (i == *count) {
        if (i >= capacity) return 0;
        groups[i].id = key;
        groups[i].percent = 0;
        ++*count;
    }
    groups[i].percent += percent;
    return 1;
}
static int busiest(const Engine *groups, size_t count) {
    if (!count) return -1;
    double result = 0;
    for (size_t i = 0; i < count; i++)
        if (groups[i].percent > result) result = groups[i].percent;
    return result >= 100 ? 100 : (int)(result + 0.5);
}
#endif
