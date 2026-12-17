import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
plt.rcParams.update({"font.family":"serif","font.size":8,"axes.linewidth":0.6,
    "xtick.major.width":0.6,"ytick.major.width":0.6,"pdf.fonttype":42,"mathtext.fontset":"cm","font.serif":["DejaVu Serif"]})
U=[1,2,4,8]; lut=[79,164,322,630]; T=[2.364,4.294,8.362,16.640]
thr=[u/t*1e3 for u,t in zip(U,T)]
hc_lut, hc_thr = 19120, 14.2346*1e3/3.276
ceil = 1e3/2.045
fig,ax=plt.subplots(figsize=(3.4,2.3))
ax.axhline(ceil,color="0.55",lw=0.8,ls="--",zorder=1)
ax.text(3.5e4,ceil*1.06,r"unrolling limit $1/t_{\mathrm{step}}$",ha="right",va="bottom",fontsize=7,color="0.3")
ax.plot(lut,thr,"-o",color="0.25",ms=4,lw=1.0,mfc="white",mew=1.0,zorder=3)
for u,x,y in zip(U,lut,thr):
    ax.annotate(f"$U{{=}}{u}$" if u>1 else "serial",(x,y),xytext=(0,-7),textcoords="offset points",ha="center",va="top",fontsize=7)
ax.plot([hc_lut],[hc_thr],"s",color="black",ms=5,zorder=3)
ax.annotate("H-Cert\n$P{=}32$, $L{=}1024$",(hc_lut,hc_thr),xytext=(-8,0),textcoords="offset points",ha="right",va="center",fontsize=7)
ax.set_xscale("log"); ax.set_yscale("log")
ax.set_xlim(50,4e4); ax.set_ylim(250,7000)
from matplotlib.ticker import FixedLocator,NullLocator,FuncFormatter
ax.yaxis.set_major_locator(FixedLocator([300,500,1000,2000,5000]));ax.yaxis.set_minor_locator(NullLocator());ax.yaxis.set_major_formatter(FuncFormatter(lambda v,_:f"{v:,.0f}"))
ax.set_xlabel("CLB LUTs"); ax.set_ylabel("Throughput (MS/s)")
ax.grid(True,which="major",color="0.88",lw=0.5); ax.set_axisbelow(True)
for s in ("top","right"): ax.spines[s].set_visible(False)
fig.tight_layout(pad=0.3)
fig.savefig("throughput_vs_area.pdf"); fig.savefig("throughput_vs_area.png",dpi=200)
