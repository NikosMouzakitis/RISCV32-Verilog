# view3d.py — KLayout startup script used by view3d.sh (klayout ... -r view3d.py).
#
# KLayout quits as soon as a "-r" script returns, which is why running the
# D25 file directly with -r opened the window for a moment and closed it.
# This script runs after the GDS is loaded, starts the D25 (3D) view, then
# enters the GUI event loop itself, so KLayout stays open until you close it.
import pya

pya.Macro(d25).run()                    # noqa: F821  (d25 is set by -rd d25=...)
pya.Application.instance().exec_()
