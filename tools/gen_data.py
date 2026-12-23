"""Genera res://data/*.json a partir del GDD (Petri_GDD_Godot_v1.2.json).

Uso:  python -I tools/gen_data.py
Las tablas del GDD son la fuente de verdad. Aquí solo se normalizan (ids ASCII,
números en vez de texto) y se agregan campos de arte marcados como tales.
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GDD = json.loads((ROOT / "Petri_GDD_Godot_v1.2.json").read_text(encoding="utf-8"))
OUT = ROOT / "data"
OUT.mkdir(exist_ok=True)

MEDIO_ID = {
    "LB": "lb", "YPD": "ypd", "TAP": "tap", "Medio marino": "marino", "MRS": "mrs",
    "Medio halófilo": "halofilo", "Zarrouk": "zarrouk", "Medio Euglena": "euglena",
    "Infusión + presas": "infusion", "Soya-manitol": "soya_manitol", "R2A": "r2a",
    "Medio Thermus": "thermus", "TGY": "tgy", "Avena en agar": "avena", "Medio Volvox": "volvox",
}

# Campos de arte / ilustración (no son datos biológicos de crecimiento).
# Tamaños aproximados en micrómetros: se muestran siempre como "aprox.".
ARTE = {
    "b_subtilis": {"forma": "bacilo", "color": "#EEE9DD", "borde": 0.20, "largo_um": 4.0, "ancho_um": 0.8},
    "s_cerevisiae": {"forma": "levadura", "color": "#F1E4C8", "borde": 0.03, "largo_um": 5.0, "ancho_um": 4.0},
    "c_reinhardtii": {"forma": "alga_biflagelada", "color": "#7FA65A", "borde": 0.06, "largo_um": 10.0, "ancho_um": 8.0},
    "a_fischeri": {"forma": "vibrio", "color": "#ECE5D2", "borde": 0.05, "largo_um": 2.5, "ancho_um": 0.7, "brillo": "#7FE0D0"},
    "e_coli": {"forma": "bacilo", "color": "#EDE6D6", "borde": 0.05, "largo_um": 2.0, "ancho_um": 0.8},
    "l_plantarum": {"forma": "bacilo", "color": "#F2EEE3", "borde": 0.04, "largo_um": 3.0, "ancho_um": 0.9},
    "h_salinarum": {"forma": "bacilo", "color": "#C9607A", "borde": 0.05, "largo_um": 5.0, "ancho_um": 0.6},
    "spirulina": {"forma": "filamento", "color": "#3F7F6A", "borde": 0.10, "largo_um": 300.0, "ancho_um": 8.0},
    "euglena": {"forma": "euglena", "color": "#6C9B4F", "borde": 0.10, "largo_um": 50.0, "ancho_um": 10.0},
    "paramecium": {"forma": "ciliado", "color": "#E8E1D0", "borde": 0.10, "largo_um": 200.0, "ancho_um": 50.0},
    "streptomyces": {"forma": "hifas", "color": "#4A6FA5", "borde": 0.25, "largo_um": 20.0, "ancho_um": 1.0},
    "janthinobacterium": {"forma": "bacilo", "color": "#6B4A9A", "borde": 0.05, "largo_um": 3.0, "ancho_um": 0.8},
    "t_aquaticus": {"forma": "bacilo", "color": "#E8C96A", "borde": 0.05, "largo_um": 5.0, "ancho_um": 0.6},
    "deinococcus": {"forma": "tetrada", "color": "#E59A8A", "borde": 0.04, "largo_um": 2.5, "ancho_um": 2.5},
    "volvox": {"forma": "esfera_colonial", "color": "#5E9A4E", "borde": 0.03, "largo_um": 500.0, "ancho_um": 500.0},
    "physarum": {"forma": "plasmodio", "color": "#E8C33A", "borde": 0.35, "largo_um": 5000.0, "ancho_um": 5000.0},
}


def num(s: str) -> float:
    return float(s.replace(",", "."))


def parse_sal(texto: str) -> dict:
    m = re.match(r"\s*([\d,\.]+)\s*[–-]\s*([\d,\.]+)", texto)
    if not m:
        raise ValueError(texto)
    return {
        "min": num(m.group(1)),
        "max": num(m.group(2)),
        "requiere": "requiere" in texto,
        "por_verificar": "verificar" in texto,
        "texto": texto,
    }


def parse_o2(texto: str) -> str:
    t = texto.lower()
    if t.startswith("facultativo"):
        return "facultativo"
    if t.startswith("aerotolerante"):
        return "aerotolerante"
    if t.startswith("aerobio"):
        return "aerobio"
    raise ValueError(texto)


def parse_luz(texto: str) -> dict:
    m = re.match(r"Sí \((\d+):(\d+)\)", texto)
    if m:
        return {"fotosintetico": True, "horas_luz": int(m.group(1)), "horas_oscuridad": int(m.group(2)), "texto": texto}
    return {"fotosintetico": False, "horas_luz": 0, "horas_oscuridad": 0, "texto": texto}


def version_id(v: str) -> str:
    return {"MVP": "mvp", "1.0": "v1", "Después": "despues", "Inicial": "mvp"}[v]


species = []
for e in GDD["especies"]:
    td_juego = max(5.0, min(12.0, 7.0 * (e["td_real_min"] / 60.0) ** 0.2))
    species.append({
        "id": e["id"],
        "nombre_comun": e["nombre_comun"],
        "nombre_cientifico": e["nombre_cientifico"],
        "grupo": e["grupo"],
        "bsl": e["bsl"],
        "latencia": e["latencia"],
        "temperatura": e["temperatura_c"],
        "ph": e["ph"],
        "sal": parse_sal(e["sal_nacl"]),
        "oxigeno": parse_o2(e["oxigeno"]),
        "oxigeno_texto": e["oxigeno"],
        "luz": parse_luz(e["luz"]),
        "medio": MEDIO_ID[e["medio"]],
        "td_real_min": e["td_real_min"],
        "td_juego_h": round(td_juego, 2),
        "movil": e["movil"],
        "rasgo_unico": e["rasgo_unico"],
        "version": version_id(e["version"]),
        "desbloqueo": e["desbloqueo"],
        "revision_cientifica": e["revision_cientifica"],
        "plasmidos": 0 if e["grupo"].startswith(("Alga", "Protista", "Cianobacteria", "Amebozoo")) else (3 if e["id"] == "e_coli" else 2),
        "arte": ARTE[e["id"]],
    })

# Medios. pH y sal iniciales: valores habituales de laboratorio, aproximados.
MEDIO_EXTRA = {
    "lb": {"ph": 7.0, "sal": 1.0, "color": "#E6D3A3", "nota": "LB Miller: 10 g/L de NaCl (aprox. 1 %)"},
    "ypd": {"ph": 6.5, "sal": 0.0, "color": "#E8D9B5", "nota": "pH aprox."},
    "tap": {"ph": 7.0, "sal": 0.0, "color": "#DCE6C8", "nota": "pH aprox."},
    "marino": {"ph": 7.5, "sal": 2.5, "color": "#D6E2DC", "nota": "Sal y pH aprox. dentro del rango de A. fischeri"},
}
media = []
for m in GDD["medios"]:
    mid = MEDIO_ID[m["medio"]]
    extra = MEDIO_EXTRA.get(mid, {"ph": None, "sal": None, "color": "#E6D3A3", "nota": "pendiente"})
    media.append({"id": mid, "nombre": m["medio"], "para": m["para"], "version": version_id(m["version"]), **extra})

EQUIPO_ID = {
    "Incubadora": "incubadora", "Agitador orbital": "agitador", "Lámpara con temporizador": "lampara",
    "Dosificador de pH": "dosificador", "Bomba de medio": "bomba", "Campana de flujo laminar": "campana",
    "Refrigerador": "refrigerador", "Microscopio": "microscopio", "Cámara": "camara",
}
NIVEL_INICIAL = {"incubadora": 1, "refrigerador": 1, "microscopio": 2}
equipment = []
for q in GDD["equipo"]:
    qid = EQUIPO_ID[q["equipo"]]
    equipment.append({
        "id": qid, "nombre": q["equipo"], "niveles": int(q["niveles"]),
        "efecto": q["efecto"], "nivel_inicial": NIVEL_INICIAL.get(qid, 0),
    })

EVENTO_ID = {
    "Contaminación por moho": "moho", "Colonias intrusas": "intrusas", "Bacteriófago": "fago",
    "Apagón": "apagon", "Ola de calor": "ola_calor", "Desecación": "desecacion",
    "Esporulación masiva": "esporulacion", "Quórum": "quorum",
    "Visita de la Dra. Ochoa": "visita", "Feria de ciencias": "feria",
}
EVENTO_MVP = {"moho", "intrusas", "fago", "apagon", "ola_calor", "desecacion", "esporulacion", "quorum"}
EVENTO_ATLAS = {"moho": "atl_penicilina", "fago": "atl_fagos", "esporulacion": "atl_endospora", "quorum": "atl_quorum"}
events = []
for ev in GDD["eventos"]:
    eid = EVENTO_ID[ev["evento"]]
    events.append({
        "id": eid, "nombre": ev["evento"], "que_pasa": ev["que_pasa"], "como_se_resuelve": ev["como_se_resuelve"],
        "en_juego": eid in EVENTO_MVP, "aleatorio": eid not in {"quorum", "visita", "feria"},
        "atlas": EVENTO_ATLAS.get(eid, ""),
    })

PROYECTO = {
    "Pan casero": {"id": "pan_casero", "tipo": "etapa", "especie": "s_cerevisiae", "etapa": 3, "ph": 5.0,
                   "premio": {"creditos": 150, "nota": "Medio MRS y lactobacilo llegan en la versión 1.0"}},
    "Luz en la oscuridad": {"id": "luz_oscuridad", "tipo": "etapa", "especie": "b_subtilis", "etapa": 4,
                            "premio": {"especie": "a_fischeri", "medio": "marino"}},
    "Fototaxis": {"id": "fototaxis", "tipo": "fototaxis", "especie": "c_reinhardtii", "segundos": 10,
                  "premio": {"equipo": "lampara", "nivel": 2}},
    "Colección completa": {"id": "coleccion", "tipo": "banco", "cantidad": 16, "premio": {"titulo": "Bata dorada"}},
}
projects = []
for p in GDD["proyectos_ejemplo"]:
    spec = PROYECTO.get(p["proyecto"])
    base = {"nombre": p["proyecto"], "reto": p["reto"], "recompensa": p["recompensa"]}
    if spec:
        projects.append({**base, **spec, "en_juego": True})
    else:
        slug = re.sub(r"[^a-z0-9]+", "_", p["proyecto"].lower().encode("ascii", "ignore").decode()).strip("_")
        projects.append({**base, "id": slug, "tipo": "pendiente", "en_juego": False})

f = GDD["formulas"]
balance = {
    "_nota": "Constantes de 'formulas' del GDD. Las marcadas 'ajuste_' se calibraron para reproducir 'simulacion_referencia' (±0,3 días).",
    "ks_nutrientes": 10.0,
    "consumo_base": 10.0,
    "desechos_base": 1.2,
    "td_ref_h": 7.0,
    "duplicaciones_totales": f["duplicaciones_totales"],
    "freno_d": 25.0,
    "freno_min": 0.05,
    "paso_min": f["paso_simulacion_min"],
    "max_offline_dias": f["max_simulacion_offline_dias"],
    "etapas": [0, 3, 8, 13, 18, 22],
    "nombres_etapa": [e["nombre"] for e in GDD["etapas"]],
    "desbloqueos_etapa": [e["desbloquea"] for e in GDD["etapas"]],
    "alimentar": 40.0,
    "alimentar_equivocado": 10.0,
    "medio_equivocado_ambiente": 0.95,
    "medio_equivocado_horas": 12.0,
    "ph_gota": 0.3,
    "sal_paso": 0.5,
    "oxigeno_horas": 8.0,
    "ajuste_o2_sin_agitar": {"aerobio": 0.35, "facultativo": 0.9, "aerotolerante": 1.0},
    "luz_apagada": 0.1,
    "luz_constante": 0.95,
    "temp_brusca": 10.0,
    "temp_brusca_vinculo": -10.0,
    "acariciar_max_dia": 5,
    "latencia_umbral": 0.15,
    "latencia_horas": 6.0,
    "germinacion_horas": 0.5,
    "ajuste_resiembra_bot": 55.0,
    "vinculo_base": 5.0,
    "vinculo_mult": 6.0,
    "vinculo_exp": 1.35,
    "vinculo_nivel_max": f["vinculo_nivel_max_por_generacion"],
    "vinculo_xp_por_duplicacion": 8.0,
    "vinculo_xp_cuidado": 2.0,
    "creditos_por_duplicacion": 12,
    "creditos_por_cuidado": 2,
    "creditos_bono_diario": 15,
    "banco_bono": 0.02,
    "costo_equipo_base": 120.0,
    "costo_equipo_factor": 1.6,
    "mutacion_probabilidad_diaria": GDD["mutacion_probabilidad_diaria"],
    "evento_probabilidad_diaria": 0.25,
    "campana_reduccion": 0.3,
    "refrigerador_dias": [3, 7],
    "refrigerador_temp": 4.0,
    "temp_ambiente_lab": 22.0,
    "ola_calor_extra": 8.0,
    "apagon_horas": 3.0,
    "moho_retirar_horas": 2.0,
    "moho_factor": 0.8,
    "intrusas_factor": 0.85,
    "fago_factor": 0.5,
    "moho_desechos_h": 1.0,
    "desecacion_nutrientes": -30.0,
    "esporulacion_horas": 2.0,
}

mutations = []
MUT_ID = {
    "Termotolerante": "termotolerante", "Psicrotolerante": "psicrotolerante", "Acidotolerante": "acidotolerante",
    "Halotolerante": "halotolerante", "Crecimiento rápido": "rapido", "Eficiente": "eficiente",
    "Biopelícula": "biopelicula", "Nadadora": "nadadora",
}
for m in GDD["mutaciones"]:
    mutations.append({"id": MUT_ID[m["mutacion"]], "nombre": m["mutacion"], "como": m["como_se_logra"], "efecto": m["efecto"]})


def dump(name, data):
    (OUT / name).write_text(json.dumps(data, ensure_ascii=False, indent=1), encoding="utf-8")


# Cambios de la 0.2 que no están en el GDD (ranuras, microscopio por niveles, conteo…).
AJUSTES = json.loads((Path(__file__).resolve().parent / "ajustes_0_2.json").read_text(encoding="utf-8"))
balance.update(AJUSTES["balance"])
por_id = {e["id"]: e for e in equipment}
equipment = [{**por_id.get(i, {}), **AJUSTES["equipment"][i]} for i in AJUSTES["equipment_orden"]]

dump("species.json", species)
dump("media.json", media)
dump("equipment.json", equipment)
dump("events.json", events)
dump("projects.json", projects)
dump("balance.json", balance)
dump("mutations.json", mutations)
dump("reference.json", GDD["simulacion_referencia"])
print("OK", len(species), "especies")
sys.exit(0)
