# Ritar grafik/appikon.svg: två hyllplan med appar på (Tegel-familjen).
# Kör: python3 -I grafik/rita-appikon.py
import pathlib

PLATTA, MOTIV, ACCENT = "#A9523A", "#F5F1E6", "#2E5A45"
RUTA = 240                 # en app på hyllan
LUCKA = 50                 # mellan apparna
PLAN_H = 80                # hyllplanets tjocklek
PLAN_X, PLAN_B = 72, 880   # hyllplanet går nästan kant till kant (86 % av plattan)
OVER_PLAN = 22             # luft mellan app och hyllplan
MELLAN = 50                # luft mellan övre planet och nedre raden
LITEN = 132                # den gröna saken på nedre planet

hojd = 2 * (RUTA + OVER_PLAN + PLAN_H) + MELLAN
y0 = (1024 - hojd) // 2
x0 = (1024 - (3 * RUTA + 2 * LUCKA)) // 2
kolumner = [x0 + i * (RUTA + LUCKA) for i in range(3)]

rad1 = y0
plan1 = rad1 + RUTA + OVER_PLAN
rad2 = plan1 + PLAN_H + MELLAN
plan2 = rad2 + RUTA + OVER_PLAN

def ruta(x, y):
    return f'<rect x="{x}" y="{y}" width="{RUTA}" height="{RUTA}" rx="58"/>'

def plan(y):
    return f'<rect x="{PLAN_X}" y="{y}" width="{PLAN_B}" height="{PLAN_H}" rx="{PLAN_H // 2}"/>'

# Den gröna detaljen står på nedre planet, där det finns en plats ledig.
gx = kolumner[2] + (RUTA - LITEN) // 2
gy = rad2 + RUTA - LITEN

svg = f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">
  <!-- Tegel, Criteros egna verktyg: platta {PLATTA}, motiv {MOTIV}, accent {ACCENT}.
       Hyllan: två hyllplan med appar på. Den gröna är den man tar ned.
       Ritas av grafik/rita-appikon.py. -->
  <rect width="1024" height="1024" fill="{PLATTA}"/>
  <g fill="{MOTIV}">
    {ruta(kolumner[0], rad1)}
    {ruta(kolumner[1], rad1)}
    {ruta(kolumner[2], rad1)}
    {plan(plan1)}
    {ruta(kolumner[0], rad2)}
    {ruta(kolumner[1], rad2)}
    {plan(plan2)}
  </g>
  <rect x="{gx}" y="{gy}" width="{LITEN}" height="{LITEN}" rx="36" fill="{ACCENT}"/>
</svg>
'''
pathlib.Path(__file__).with_name("appikon.svg").write_text(svg)
