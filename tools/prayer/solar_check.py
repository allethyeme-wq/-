# Independent implementation of the standard solar algorithm (PrayTimes.org-style, Meeus-lite)
import math, datetime
d2r=math.radians; r2d=math.degrees
def jd(y,m,d):
    if m<=2: y-=1; m+=12
    A=y//100; B=2-A+A//4
    return int(365.25*(y+4716))+int(30.6001*(m+1))+d+B-1524.5
def sunpos(j):
    D=j-2451545.0
    g=(357.529+0.98560028*D)%360
    q=(280.459+0.98564736*D)%360
    L=(q+1.915*math.sin(d2r(g))+0.020*math.sin(d2r(2*g)))%360
    e=23.439-0.00000036*D
    RA=r2d(math.atan2(math.cos(d2r(e))*math.sin(d2r(L)),math.cos(d2r(L))))/15%24
    decl=r2d(math.asin(math.sin(d2r(e))*math.sin(d2r(L))))
    EqT=q/15-RA
    if EqT>12: EqT-=24
    if EqT<-12: EqT+=24
    return decl,EqT
def times(y,m,d,lat,lng,tzoff,fajr_ang,isha_ang,asr_factor,isha_min=None):
    j=jd(y,m,d)-lng/360
    def at(t): return sunpos(j+t/24)
    def mid(t): 
        dec,eq=at(t); return (12-eq)
    noon=mid(12)
    def angle_t(a,t,ccw=False):
        dec,eq=at(t)
        x=(-math.sin(d2r(a))-math.sin(d2r(lat))*math.sin(d2r(dec)))/(math.cos(d2r(lat))*math.cos(d2r(dec)))
        return r2d(math.acos(max(-1,min(1,x))))/15
    def asr_t(f,t):
        dec,eq=at(t)
        a=-r2d(math.atan(1/(f+math.tan(d2r(abs(lat-dec))))))
        return angle_t(a,t)
    # iterate
    T={}
    fajr=noon-angle_t(fajr_ang,5); sunrise=noon-angle_t(0.833,6); dhuhr=noon
    asr=noon+asr_t(asr_factor,15); maghrib=noon+angle_t(0.833,18)
    isha=noon+angle_t(isha_ang,21) if isha_min is None else maghrib+isha_min/60
    adj=tzoff-lng/15
    fmt=lambda h:(lambda m:f"{int(m//60)%24:02d}:{int(round(m%60)) if round(m%60)<60 else 59:02d}")(h*60)
    return {k:fmt(v+adj) for k,v in dict(Fajr=fajr,Sunrise=sunrise,Dhuhr=dhuhr,Asr=asr,Maghrib=maghrib,Isha=isha).items()}
print("NY ISNA 2026-09-23 (EDT -4)", times(2026,9,23,40.7128,-74.0060,-4,15,15,1))
print("Toronto ISNA 2026-09-23", times(2026,9,23,43.6532,-79.3832,-4,15,15,1))
print("London MWL 2026-09-23 (BST +1)", times(2026,9,23,51.5074,-0.1278,1,18,17,1))
print("Istanbul MWL 2026-09-23 (+3) [aladhan matched]", times(2026,9,23,41.0082,28.9784,3,18,17,1))
