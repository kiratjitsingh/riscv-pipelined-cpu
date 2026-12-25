import subprocess
import os
import glob

os.makedirs("build", exist_ok=True)

rtl = glob.glob("rtl/*.sv")

for tb in sorted(glob.glob("tb/*.sv")):
    name = os.path.basename(tb).replace(".sv", "")
    sim = "build/" + name

    print("\nRunning", name, flush=True)

    subprocess.run(["iverilog", "-g2012", "-s", name,
                    "-o", sim] + rtl + [tb], check=True)

    subprocess.run(["vvp", sim], check=True)

for name in ["pipeline_cpu_tb", "fault_tb"]:
    print("\nRunning", name, "without forwarding", flush=True)

    subprocess.run(["iverilog", "-g2012", "-s", name,
                    "-P" + name + ".ENABLE_FORWARDING=0",
                    "-o", "build/baseline_sim"] +
                   rtl + ["tb/" + name + ".sv"], check=True)

    subprocess.run(["vvp", "build/baseline_sim"], check=True)

print("\nAll simulations completed")
