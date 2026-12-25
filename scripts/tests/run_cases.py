"""Run test modules or single cases with unittest, for the hosted jobs.

    python3 run_cases.py MODULE_OR_CASE...

- A case that hangs ends as an error of its own, with the line where it stood, so the job names it.
- A module runs the cases that it defines. A class that it imports or extends has its cases in the module
  that defines them, and running them again finds nothing new.
- No case reaches a real remote. Git refuses each protocol but local files and ssh, and ssh leads nowhere
  unless the case brings a transport of its own.
"""

import os
import signal
import sys
import unittest

LONGEST = 300


class Limited(unittest.TextTestResult):
    def startTest(self, test):
        super().startTest(test)

        def end(_signal, _frame):
            raise TimeoutError(f"{test.id()} did not end within {LONGEST} seconds")

        signal.signal(signal.SIGALRM, end)
        signal.setitimer(signal.ITIMER_REAL, LONGEST)

    def stopTest(self, test):
        signal.setitimer(signal.ITIMER_REAL, 0)
        super().stopTest(test)


def cases(suite):
    for item in suite:
        if isinstance(item, unittest.TestSuite):
            yield from cases(item)
        else:
            yield item


def chosen(name):
    """The cases of a name. The module of a case that was named alone is not asked."""
    found = list(cases(unittest.defaultTestLoader.loadTestsFromName(name)))
    if "." in name:
        return found
    home = lambda case: getattr(getattr(type(case), case._testMethodName, None), "__module__", name)
    return [case for case in found if home(case) == name or not home(case).startswith("test_")]


def main(names):
    os.environ |= {"GIT_ALLOW_PROTOCOL": "file:ssh", "GIT_SSH_COMMAND": "false"}
    sys.path.insert(0, os.getcwd())
    suite = unittest.TestSuite(case for name in names for case in chosen(name))
    result = unittest.TextTestRunner(verbosity=2, resultclass=Limited).run(suite)
    return 0 if result.wasSuccessful() and result.testsRun else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
