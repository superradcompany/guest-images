/* Marks Runner.Listener non-dumpable before main() runs so same-UID workflow
 * processes cannot inspect /proc/<listener_pid>/environ (which Linux preserves
 * from the initial execve envp even after .NET clears the variable). Clears
 * LD_PRELOAD immediately so Runner.Worker and workflow child processes run
 * with a clean environment and normal dumpability. */
#define _GNU_SOURCE
#include <stdlib.h>
#include <sys/prctl.h>

__attribute__((constructor)) static void msb_harden_listener(void) {
    (void)prctl(PR_SET_DUMPABLE, 0, 0, 0, 0);
    (void)unsetenv("LD_PRELOAD");
}
