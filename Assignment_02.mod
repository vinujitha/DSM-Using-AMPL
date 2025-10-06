# Use reset to clear memory for AMPL
reset;

set J := 1..24;      # hours
set A := 1..8;       # appliances
set F {A};           # forbidden hours for each appliance

param price {J};       # hourly price
param E {A};           # daily energy requirement
param Pow {A};         # rated power of each appliance
param minLoad {A};     # Adjustable load minimum power
param maxLoad {A};     # Adjustable maximum load
param minConsec {A};   # minimum consecutive operating hours

data Assignment_data.txt;

# -------- Decision variables --------
var x {A,0..24} binary;          # ON/OFF indicator (with x[*,0] defined)
let {a in A} x[a,0] := 0;

var PowVar {A,J} >= 0;           # scheduled power (kW)

# Aggregates for reporting/plots
var Tot   {J} >= 0;              # total scheduled power each hour
var CostH {J} >= 0;              # hourly cost = price * Tot

# -------- Objective --------
minimize obj:
    sum {a in A, j in J} price[j] * PowVar[a,j];

# -------- Constraints --------

# Daily energy requirement per appliance
subject to daily_energy {a in A}:
    sum {j in J} PowVar[a,j] = E[a];

# Power bounds linked to ON/OFF
subject to load_lower {a in A, j in J}:
    PowVar[a,j] >= minLoad[a] * x[a,j];

subject to load_upper {a in A, j in J}:
    PowVar[a,j] <= maxLoad[a] * x[a,j];

# Forbidden hours (ensure F[a] only contains hours in 1..24)
subject to forbidden {a in A, j in F[a]}:
    x[a,j] = 0;

# Non-cyclic minimum consecutive hours (no wrap over midnight)
subject to min_consec {a in A, j in 1..(24-(minConsec[a]-1))}:
    sum {k in j..j+minConsec[a]-1} x[a,k]
        >= minConsec[a] * (x[a,j] - x[a,j-1]);

# Aggregate definitions (needed for CSV export)
subject to def_Tot {j in J}:
    Tot[j] = sum {a in A} PowVar[a,j];

subject to def_CostH {j in J}:
    CostH[j] = price[j] * Tot[j];

# -------- Solve --------
option solver gurobi;
option gurobi_options 'mipgap=0.0 timelim=90';
solve;

display obj;
display x;
display PowVar;

# -------- Robust Visualization Exports (CSV) --------

# 1) Power schedule CSV: Hour, Total, A1..A|A|
printf "Hour,Total" > "schedule_power.csv";
for {a in A} printf ",A%d", a >> "schedule_power.csv";
printf "\n" >> "schedule_power.csv";
for {j in J} {
    printf "%d,%.6f", j, Tot[j] >> "schedule_power.csv";
    for {a in A} printf ",%.6f", PowVar[a,j] >> "schedule_power.csv";
    printf "\n" >> "schedule_power.csv";
}

# 2) ON/OFF raster CSV: Hour, A1..A|A|
printf "Hour" > "schedule_onoff.csv";
for {a in A} printf ",A%d", a >> "schedule_onoff.csv";
printf "\n" >> "schedule_onoff.csv";
for {j in J} {
    printf "%d", j >> "schedule_onoff.csv";
    for {a in A} printf ",%d", x[a,j] >> "schedule_onoff.csv";
    printf "\n" >> "schedule_onoff.csv";
}

# 3) Cost breakdown CSV
printf "Hour,Price,TotalPower,HourlyCost\n" > "schedule_cost.csv";
for {j in J} {
    printf "%d,%g,%.6f,%.6f\n", j, price[j], Tot[j], CostH[j] >> "schedule_cost.csv";
}

# Optional quick console print
display {j in J} (j, Tot[j], CostH[j]);
