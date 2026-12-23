"""Writes test/calc_reference_cases.dart. Usage: python cases.py OUTPUT"""
import sys
import random, math, struct, datetime as D
import numpy as np, scipy, scipy.stats as st, sympy as sp, numpy_financial as nf, ephem, pint, convertdate as cd
from scipy import constants as K, integrate, optimize
from geographiclib.geodesic import Geodesic
R=random.Random(7); out=[]; txt=[]
def n(e,v,tol=1e-11): out.append((e,float(v),tol))
def t(e,v): txt.append((e,str(v)))
f=lambda a,b,d=3: round(R.uniform(a,b),d)
for _ in range(4):
    m,s,x=f(-5,5),f(.1,4),f(-8,8)
    n(f'normdist({x}, {m}, {s})',st.norm.pdf(x,m,s)); n(f'normdist({x}, {m}, {s}, 1)',st.norm.cdf(x,m,s))
    p=f(.001,.999); n(f'normdistinv({p}, {m}, {s})',st.norm.ppf(p,m,s),1e-10)
    d=f(.5,40); n(f'tdist({x}, {d})',st.t.pdf(x,d)); n(f'tdist({x}, {d}, 1)',st.t.cdf(x,d)); n(f'tdistinv({p}, {d})',st.t.ppf(p,d),1e-9)
    y=f(.01,30); n(f'chisqdist({y}, {d})',st.chi2.pdf(y,d)); n(f'chisqdist({y}, {d}, 1)',st.chi2.cdf(y,d)); n(f'chisqdistinv({p}, {d})',st.chi2.ppf(p,d),1e-9)
    d2=f(1,60); z=f(.05,6); n(f'fdist({z}, {d}, {d2})',st.f.pdf(z,d,d2)); n(f'fdist({z}, {d}, {d2}, 1)',st.f.cdf(z,d,d2)); n(f'fdistinv({p}, {d}, {d2})',st.f.ppf(p,d,d2),1e-9)
    k,th=f(.3,9),f(.2,5); n(f'gammadist({y}, {k}, {th})',st.gamma.pdf(y,k,scale=th)); n(f'gammadist({y}, {k}, {th}, 1)',st.gamma.cdf(y,k,scale=th))
    u=f(.01,.99); a,b=f(.4,9),f(.4,9); n(f'betadist({u}, {a}, {b})',st.beta.pdf(u,a,b)); n(f'betadist({u}, {a}, {b}, 1)',st.beta.cdf(u,a,b))
    n(f'weibulldist({y}, {th}, {k})',st.weibull_min.pdf(y,k,scale=th),1e-10); n(f'weibulldist({z}, {th}, {k}, 1)',st.weibull_min.cdf(z,k,scale=th),1e-10); n(f'wblinv({p}, {th}, {k})',st.weibull_min.ppf(p,k,scale=th),1e-10)
    n(f'cauchydist({x}, {m}, {s})',st.cauchy.pdf(x,m,s)); n(f'logistic({x}, {s}, {m})',st.logistic.pdf(x,m,s)); n(f'pareto({z+1}, {k}, 1, 1)',st.pareto.cdf(z+1,k))
    n(f'rayleigh({z}, {s})',st.rayleigh.pdf(z,scale=s)); n(f'expondist({z}, {k})',st.expon.pdf(z,scale=1/k))
    N,P=R.randint(5,200),f(.05,.95); K1=R.randint(0,N); n(f'binompmf({K1}, {N}, {P})',st.binom.pmf(K1,N,P),1e-10); n(f'binomcdf({K1}, {N}, {P})',st.binom.cdf(K1,N,P),1e-10)
    mu=f(.2,60); K2=R.randint(0,80); n(f'poipmf({K2}, {mu})',st.poisson.pmf(K2,mu),1e-10); n(f'poicdf({K2}, {mu})',st.poisson.cdf(K2,mu),1e-10)
    T=R.randint(20,80);M=R.randint(3,T);dr=R.randint(2,T);h=min(M,dr)//2+max(0,dr+M-T)//2; n(f'hyperpmf({h}, {T}, {M}, {dr})',st.hypergeom.pmf(h,T,M,dr),1e-9); n(f'hypercdf({h}, {T}, {M}, {dr})',st.hypergeom.cdf(h,T,M,dr),1e-9)
for size in (7,12):
    v=[f(-20,40,2) for _ in range(size)]; w=[f(.1,9,2) for _ in range(size)]; L=str(v); W=str(w)
    for name,val in dict(mean=np.mean(v),median=np.median(v),var=np.var(v,ddof=1),varp=np.var(v),stdev=np.std(v,ddof=1),stdevp=np.std(v),stderr=st.sem(v),mad=st.median_abs_deviation(v),rms=np.sqrt(np.mean(np.square(v)))).items(): n(f'{name}({L})',val)
    n(f'geomean({W})',st.gmean(w)); n(f'harmmean({W})',st.hmean(w)); n(f'weighmean({L}, {W})',np.average(v,weights=w))
    n(f'pearson({L}, {W})',st.pearsonr(v,w)[0]); n(f'spearman({L}, {W})',st.spearmanr(v,w)[0]); n(f'cov({L}, {W})',np.cov(v,w)[0][1])
    n(f'ttest({L}, {W})',st.ttest_ind(v,w)[0]); n(f'pttest({L}, {W})',st.ttest_rel(v,w)[0])
    n(f'trimmean({L}, 20%)',st.trim_mean(v,.2)); n(f'winsormean({L}, 20%)',np.mean(st.mstats.winsorize(np.array(v),(.2,.2))))
    for i,mth in enumerate(['inverted_cdf','averaged_inverted_cdf','closest_observation','interpolated_inverted_cdf','hazen','weibull','linear','median_unbiased','normal_unbiased'],1):
        for q in (10,25,63): n(f'percentile({L}, {q}, {i})',np.percentile(v,q,method=mth))
for _ in range(5):
    r,N,pv,pm,fv=f(.001,.03,4),R.randint(6,360),R.randint(1000,90000),R.randint(-900,-50),R.randint(-5000,5000)
    for w in (0,1):
        n(f'fv({r}, {N}, {pm}, {pv}, {w})',nf.fv(r,N,pm,pv,w)); n(f'pv({r}, {N}, {pm}, {fv}, {w})',nf.pv(r,N,pm,fv,w)); n(f'pmt({r}, {N}, {pv}, {fv}, {w})',nf.pmt(r,N,pv,fv,w))
        c=R.randint(1,N); n(f'ipmt({r}, {c}, {N}, {pv}, {fv}, {w})',float(nf.ipmt(r,c,N,pv,fv,w)),1e-8); n(f'ppmt({r}, {c}, {N}, {pv}, {fv}, {w})',float(nf.ppmt(r,c,N,pv,fv,w)),1e-8)
    big=float(nf.pmt(r,N,pv)); n(f'nper({r}, {round(big*1.1,2)}, {pv})',nf.nper(r,round(big*1.1,2),pv),1e-9); n(f'rate({N}, {round(big,2)}, {pv})',nf.rate(N,round(big,2),pv,0),1e-6)
for _ in range(12):
    a,b,c,d=f(-80,80,4),f(-179,179,4),f(-80,80,4),f(-179,179,4); g=Geodesic.WGS84.Inverse(a,b,c,d)
    if g['a12']<178: n(f'geodistance({a}, {b}, {c}, {d}) to m',g['s12'],1e-9)
# numeric analysis
n('nintegrate(exp(-x^2), -3, 5)',integrate.quad(lambda x:math.exp(-x*x),-3,5,epsabs=1e-13)[0],1e-10)
n('nintegrate(sqrt(x), 0, 2)',2/3*2**1.5,1e-9); n('nintegrate(sin(10*x)*x, 0, 4)',integrate.quad(lambda x:math.sin(10*x)*x,0,4,epsabs=1e-13)[0],1e-9)
n('newtonsolve(exp(x) = 3*x + 2, 3)',optimize.brentq(lambda x:math.exp(x)-3*x-2,1,4,xtol=1e-14),1e-11)
n('nderivative(sin(x)*exp(x), 1.3)',math.exp(1.3)*(math.sin(1.3)+math.cos(1.3)),1e-9)
# number theory, exact
for _ in range(5):
    a=R.randint(10**9,10**12); t(f'nextprime({a})' if False else f'{a} to factors',' × '.join(f'{p}^{e}' if e>1 else str(p) for p,e in sorted(sp.factorint(a).items()))); 
    t(f'totient({a//1000})',sp.totient(a//1000)); m=R.randint(3,200); t(f'fibonacci({m})',sp.fibonacci(m)); t(f'primePi({m*50})',sp.primepi(m*50)); t(f'nthprime({m*20})',sp.prime(m*20)); n(f'bernoulli({2*(m%15+1)})',sp.bernoulli(2*(m%15+1)))
# IEEE 754
for v in (0.1,-2.5,3.14159265,1e-40,6.02e23,1/3):
    s=repr(v)
    t(f'({s}) to fp32','0b'+format(struct.unpack('>I',struct.pack('>f',v))[0],'032b')); t(f'({s}) to fp64','0b'+format(struct.unpack('>Q',struct.pack('>d',v))[0],'064b'))
    if abs(v)<65000: t(f'({s}) to fp16','0b'+format(struct.unpack('>H',struct.pack('>e',v))[0],'016b'))
# calendars
HM=['Nisan','Iyar','Sivan','Tammuz','Av','Elul','Tishrei','Cheshvan','Kislev','Tevet','Shevat','Adar','Adar II']
for _ in range(30):
    d=D.date(1900,1,1)+D.timedelta(R.randint(0,73000)); i=d.isoformat()
    y,m,dd=cd.julian.from_gregorian(d.year,d.month,d.day); t(f'{i} to julian',f'{y:04d}-{m:02d}-{dd:02d}')
    h=cd.hebrew.from_gregorian(d.year,d.month,d.day); t(f'{i} to hebrew',f'{h[0]}/{h[1]}/{h[2]}/{int(cd.hebrew.leap(h[0]))}')
    q=cd.islamic.from_gregorian(d.year,d.month,d.day); t(f'{i} to islamic',f'{q[0]}/{q[1]}/{q[2]}')
    c=cd.coptic.from_gregorian(d.year,d.month,d.day); t(f'{i} to coptic',f'{c[0]}/{c[1]}/{c[2]}')
    c=cd.indian_civil.from_gregorian(d.year,d.month,d.day); t(f'{i} to indian',f'{c[0]}/{c[1]}/{c[2]}')
    t(f'week({i})',d.isocalendar()[1]); t(f'yearday({i})',d.timetuple().tm_yday); t(f'weekday({i})',d.isoweekday())
for y in (1990,2005,2017,2024,2026,2033):
    for ph,fn in ((0,ephem.next_new_moon),(.25,ephem.next_first_quarter_moon),(.5,ephem.next_full_moon),(.75,ephem.next_last_quarter_moon)):
        s=D.date(y,R.randint(1,12),R.randint(1,28)); e=fn(s.isoformat()).datetime(); n(f'nextlunarphase({ph}, {s}) to unix',(e-D.datetime(1970,1,1)).total_seconds(),-600)
# constants against scipy CODATA 2022
C=dict(planck='Planck constant',electron_mass='electron mass',proton_mass='proton mass',neutron_mass='neutron mass',N_A='Avogadro constant',k_B='Boltzmann constant',R_inf='Rydberg constant',G_newton='Newtonian constant of gravitation')
for k,v in C.items(): n(f'{k} to si',K.value(v),1e-12)
n('constants_check',len(C)); out.pop()
# units against pint
U=pint.UnitRegistry(); Q=U.Quantity
for e,(a,b) in {'mi to km':('mile','km'),'nmi to m':('nautical_mile','m'),'furlong to m':('furlong','m'),'acre to m^2':('acre','m**2'),'ha to m^2':('hectare','m**2'),'gal to L':('gallon','L'),'pt to mL':('pint','mL'),'floz to mL':('fluid_ounce','mL'),'lb to g':('pound','g'),'oz to g':('ounce','g'),'st to kg':('stone','kg'),'hp to W':('horsepower','W'),'Btu to J':('Btu','J'),'psi to Pa':('psi','Pa'),'atm to Pa':('atm','Pa'),'mmHg to Pa':('mmHg','Pa'),'lbf to N':('lbf','N'),'kn to m/s':('knot','m/s'),'mph to m/s':('mph','m/s'),'ly to m':('light_year','m'),'pc to m':('parsec','m'),'AU to m':('astronomical_unit','m'),'dyn to N':('dyne','N'),'erg to J':('erg','J'),'Ci to Bq':('curie','Bq'),'cal to J':('calorie','J'),'kWh to MJ':('kWh','MJ'),'bbl to L':('oil_bbl','L'),'yd to m':('yard','m'),'ft to m':('foot','m'),'carat to g':('carat','g'),'troy_oz to g':('troy_ounce','g'),'slug to kg':('slug','kg'),'deg to rad':('degree','rad'),'grad to rad':('grade','rad'),'torr to Pa':('torr','Pa'),'eV to J':('eV','J'),'bu to L':('bushel','L')}.items():
    n(f'3.7 {e}',Q(3.7,a).to(b).magnitude,1e-6 if e.startswith(('ly','Btu')) else 1e-9)
with open(sys.argv[1],'w') as o:
    o.write('''// Generated by tool/calc_references/cases.py; do not edit by hand.
//
// Computed independently of CrispMath with SciPy %s, NumPy %s,
// numpy-financial, SymPy, pint, GeographicLib, ephem, convertdate and
// Python's struct module. A negative tolerance is absolute, otherwise it is
// relative.

const List<(String, double, double)> calcNumberReferences = [
'''%(scipy.__version__,np.__version__))
    for e,v,tol in out: o.write(f"  ('{e}', {v!r}, {tol!r}),\n")
    o.write('];\n\n/// Exact text; calendar rows hold year/month/day numbers.\nconst List<(String, String)> calcTextReferences = [\n')
    for e,v in txt: o.write(f"  ('{e}', '{v}'),\n")
    o.write('];\n')
print(len(out),len(txt), [x for x in out if x[1]!=x[1] or math.isinf(x[1])])
