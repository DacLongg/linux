#include <errno.h>
#include <limits.h>
#include <signal.h>
#include <stdarg.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <syslog.h>
#include <time.h>
#include <unistd.h>

static volatile sig_atomic_t g_running = 1;

static void handle_signal(int sig)
{
    (void)sig;
    g_running = 0;
}

static int parse_interval_or_default(const char *value, int default_value)
{
    char *end = NULL;
    long parsed;

    if (value == NULL || *value == '\0')
        return default_value;

    errno = 0;
    parsed = strtol(value, &end, 10);
    if (errno != 0 || end == value || *end != '\0' || parsed <= 0 || parsed > INT_MAX)
        return default_value;

    return (int)parsed;
}

static int ensure_parent_dir(const char *path)
{
    char buf[PATH_MAX];
    char *slash;

    if (strlen(path) >= sizeof(buf))
        return -1;

    strcpy(buf, path);
    slash = strrchr(buf, '/');
    if (slash == NULL)
        return 0;

    *slash = '\0';
    if (*buf == '\0')
        return 0;

    if (mkdir(buf, 0755) == 0)
        return 0;

    if (errno == EEXIST)
        return 0;

    return -1;
}

static void append_log_line(FILE *fp, const char *fmt, ...)
{
    va_list ap;

    va_start(ap, fmt);
    vfprintf(fp, fmt, ap);
    va_end(ap);
    fflush(fp);
}

int main(void)
{
    const char *log_path = getenv("LOG_FILE");
    const char *interval_env = getenv("INTERVAL");
    int interval = parse_interval_or_default(interval_env, 5);
    FILE *log_fp;

    if (log_path == NULL || *log_path == '\0')
        log_path = "/var/log/sample-app.log";

    if (ensure_parent_dir(log_path) != 0) {
        fprintf(stderr, "sample-app: failed to create log dir for %s\n", log_path);
        return 1;
    }

    log_fp = fopen(log_path, "a");
    if (log_fp == NULL) {
        perror("sample-app: fopen");
        return 1;
    }

    signal(SIGINT, handle_signal);
    signal(SIGTERM, handle_signal);

    openlog("sample-app", LOG_PID, LOG_DAEMON);

    append_log_line(log_fp, "sample-app starting (interval=%ds)\n", interval);
    syslog(LOG_INFO, "sample-app starting (interval=%ds)", interval);

    while (g_running) {
        char ts[64];
        time_t now = time(NULL);
        struct tm tm_now;

        if (localtime_r(&now, &tm_now) == NULL)
            memset(&tm_now, 0, sizeof(tm_now));

        strftime(ts, sizeof(ts), "%Y-%m-%dT%H:%M:%S%z", &tm_now);
        append_log_line(log_fp, "%s sample-app alive\n", ts);
        syslog(LOG_INFO, "%s sample-app alive", ts);

        for (int i = 0; i < interval && g_running; i++)
            sleep(1);
    }

    append_log_line(log_fp, "sample-app stopping\n");
    syslog(LOG_INFO, "sample-app stopping");

    closelog();
    fclose(log_fp);
    return 0;
}
