# Entrena el modelo de series con las medidas de cada segundo que escribe `RealSessionTests.exportFeatures` y lo guarda como
# JSON para `SetModel` (CenitMotion/Sources/CenitMotion/Resources/set-model.json).
#
# Las personas de prueba (una de cada cinco, `RealSessionTests.isTest`) no se usan para entrenar: la prueba de sesiones
# con `CENIT_DETECTOR=modelo` las usa para medir.
#
# Uso: venv/bin/python -I entrenar.py medidas.csv set-model.json   (necesita numpy y scikit-learn)
import csv, json, sys
import numpy as np
from sklearn.ensemble import RandomForestClassifier
from sklearn.metrics import roc_auc_score

source, out = sys.argv[1], sys.argv[2]
with open(source) as f:
    rows = list(csv.reader(f))
names = rows[0][3:]
data = np.array([[float(v) for v in r] for r in rows[1:]])
person, y, X = data[:, 0].astype(int), data[:, 2].astype(int), data[:, 3:]
test = person % 5 == 0
print(f'segundos: {len(y)} · en serie: {y.mean():.0%} · personas: {len(set(person))} (prueba: {len(set(person[test]))})')

forest = RandomForestClassifier(n_estimators=40, max_depth=10, min_samples_leaf=40, class_weight='balanced',
                                n_jobs=-1, random_state=7)
forest.fit(X[~test], y[~test])
p = forest.predict_proba(X[test])[:, 1]
auc = roc_auc_score(y[test], p)
acc = ((p > 0.5) == y[test]).mean()
print(f'prueba por segundo: AUC {auc:.3f} · acierto {acc:.1%}')
for name, imp in sorted(zip(names, forest.feature_importances_), key=lambda x: -x[1])[:8]:
    print(f'  {name}: {imp:.3f}')


def tree(t):
    leaf = t.children_left == -1
    value = t.value[:, 0, :]
    prob = value[:, 1] / value.sum(axis=1)
    return {
        'feature': [int(f) if not l else -1 for f, l in zip(t.feature, leaf)],
        'threshold': [float(f'{v:.6g}') if not l else 0 for v, l in zip(t.threshold, leaf)],
        'left': [int(v) for v in t.children_left],
        'right': [int(v) for v in t.children_right],
        'value': [round(float(v), 4) for v in prob],
    }


model = {
    'features': names,
    'trees': [tree(e.tree_) for e in forest.estimators_],
    'notes': f'RecoFit (Microsoft, CDLA-Permissive-2.0), {len(set(person[~test]))} personas; '
             f'prueba con {len(set(person[test]))} que no vio: AUC {auc:.3f}, acierto por segundo {acc:.1%}',
}
with open(out, 'w') as f:
    json.dump(model, f, separators=(',', ':'))
print('modelo:', out, sum(len(t['feature']) for t in model['trees']), 'nodos')
