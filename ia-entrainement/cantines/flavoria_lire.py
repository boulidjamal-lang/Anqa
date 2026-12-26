# Les pesées de FlavoriaFoodWeight1700, une ligne par aliment servi (les colonnes changent d'un fichier à l'autre).
import glob, pandas as pd
def lire(dossier):
    t = []
    for f in sorted(glob.glob(dossier + '/*.csv')):
        L = [l.rstrip('\r\n').split(',') for l in open(f, encoding='utf-8-sig')]
        tete = [c for c in L[0] if c]; c = {n: k for k, n in enumerate(tete)}
        for l in L[1:]:
            i = next((k for k in range(c['component_name'] + 1, len(l)) if l[k].startswith('tray')), None)
            if i is None: continue
            t.append(dict(session=l[c['session_id']], pesee=l[c['weighing_event_time']], balance=l[c['scale_identifier']], g=float(l[c['weight_of_a_component']] or 'nan'),
                          nom=','.join(l[c['component_name']:i]).strip(), plateau=l[i], identifie=l[i + 1] if len(l) > i + 1 else '', inscrit='non_' not in f, type=l[c['weighting_type']] if 'weighting_type' in c else ''))
    d = pd.DataFrame(t); d['pesee'] = pd.to_datetime(d.pesee, errors='coerce'); d['identifie'] = pd.to_datetime(d.identifie, errors='coerce'); d['jour'] = d.identifie.dt.strftime('%Y-%m-%d')
    return d
