import sys, os, numpy as np, scipy.io as sio, re
from scipy.signal import butter, filtfilt
m=sio.loadmat(sys.argv[1], squeeze_me=True, struct_as_record=False)
out=sys.argv[2]; os.makedirs(out, exist_ok=True)
sd=m['subject_data']; acts=list(m['exerciseConstants'].activities)
from collections import Counter
c=Counter(); n=0
b,a=butter(2,0.3/25)
for i in range(sd.shape[0]):
    for j in range(sd.shape[1]):
        r=sd[i,j]
        recs=[r] if hasattr(r,'_fieldnames') else list(r) if hasattr(r,'__len__') else []
        for rec in recs:
            reps=int(rec.activityReps) if np.size(rec.activityReps)==1 else -1
            if reps<3: continue
            A=np.atleast_2d(rec.data.accelDataMatrix); G=np.atleast_2d(rec.data.gyroDataMatrix)
            if A.shape[0]<150 or G.shape[0]<150: continue
            k=min(len(A),len(G)); A=A[:k]; G=G[:k]
            grav=filtfilt(b,a,A[:,1:4],axis=0); user=A[:,1:4]-grav
            gyro=np.radians(G[:,1:4]); t=A[:,0]-A[0,0]
            code=re.sub(r'[^A-Za-z0-9]+','-',rec.activityName)[:40]
            c[rec.activityName]+=1; n+=1
            with open(f'{out}/{n:05d}_{code}_R{reps}.csv','w') as f:
                f.write('secondsElapsed,wristMotion_rotationRateX,wristMotion_rotationRateY,wristMotion_rotationRateZ,wristMotion_gravityX,wristMotion_gravityY,wristMotion_gravityZ,wristMotion_accelerationX,wristMotion_accelerationY,wristMotion_accelerationZ,reps,activity\n')
                for q in range(k):
                    f.write('%.3f,%.5f,%.5f,%.5f,%.4f,%.4f,%.4f,%.5f,%.5f,%.5f,%d,%s\n'%(t[q],*gyro[q],*grav[q],*user[q],reps,code))
print(n); [print(v,k) for k,v in c.most_common(40)]
