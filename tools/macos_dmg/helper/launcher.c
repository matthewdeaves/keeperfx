/* "Add Dungeon Keeper Files.app" launcher: runs AddDKFiles.applescript (in
 * Contents/Resources) with osascript, passing the bundle's path. A compiled
 * launcher, unlike an osacompile applet stub, can target macOS 11. */
#include <libgen.h>
#include <limits.h>
#include <mach-o/dyld.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

int main(void) {
    char exe[PATH_MAX], real[PATH_MAX], macos[PATH_MAX], contents[PATH_MAX], bundle[PATH_MAX], script[PATH_MAX + 64];
    uint32_t n = sizeof exe;
    if (_NSGetExecutablePath(exe, &n) != 0 || !realpath(exe, real)) return 1;
    strlcpy(macos, dirname(real), sizeof macos);       /* .../Contents/MacOS */
    strlcpy(contents, dirname(macos), sizeof contents); /* .../Contents */
    strlcpy(bundle, dirname(contents), sizeof bundle);  /* .../X.app */
    snprintf(script, sizeof script, "%s/Resources/AddDKFiles.applescript", contents);
    execl("/usr/bin/osascript", "osascript", script, bundle, (char *)NULL);
    perror("osascript");
    return 1;
}
