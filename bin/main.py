import sys
import subprocess

if sys.argv[0].endswith("ui") or (len(sys.argv) > 1 and sys.argv[1] == "ui"):
  subprocess.run(["python3", "/UI/main.py"])
else:
  subprocess.run(["python3", "/Terminal/main.py"])
