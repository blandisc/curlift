import sys, os, numpy as np, scipy.io as sio
from scipy.signal import butter, filtfilt
m=sio.loadmat(sys.argv[1], squeeze_me=True, struct_as_record=False)
out=sys.argv[2]; os.makedirs(out, exist_ok=True)
limit=int(sys.argv[3]) if len(sys.argv)>3 else 10**9
sd=m['subject_data']; b,a=butter(2,0.3/25); n=0; hours=0
for i in range(sd.shape[0]):
    r=sd[i,0] if sd.ndim==2 else sd[i]
    recs=[r] if hasattr(r,'_fieldnames') else list(r) if hasattr(r,'__len__') else []
    for rec in recs:
        if n>=limit: break
        A=np.atleast_2d(rec.data.accelDataMatrix); G=np.atleast_2d(rec.data.gyroDataMatrix)
        M=rec.activityStartMatrix
        if A.shape[0]<3000 or G.shape[0]<3000 or np.size(M)==0: continue
        M=np.atleast_2d(M)
        k=min(len(A),len(G)); A=A[:k]; G=G[:k]
        grav=filtfilt(b,a,A[:,1:4],axis=0); user=A[:,1:4]-grav; gyro=np.radians(G[:,1:4]); t=A[:,0]
        n+=1; hours+=(t[-1]-t[0])/3600
        name=f'p{i:03d}-{n:04d}'
        np.savetxt(f'{out}/{name}.sesion.csv', np.column_stack([t,gyro,user,grav]), fmt='%.4f', delimiter=',')
        with open(f'{out}/{name}.series.csv','w') as f:
            for row in M:
                name=str(row[0]); reps=row[4]
                if name.lower()=='non-exercise': continue
                try: reps=int(reps)
                except: reps=-1
                f.write('%s,%.3f,%.3f,%d\n'%(name.replace(',',' '),float(row[1]),float(row[2]),reps))
print(n,'sesiones', '%.1f horas'%hours)
