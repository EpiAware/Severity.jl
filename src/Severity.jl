@doc raw"""
Estimates of the share of cases that end in death, or another severe outcome,
while an outbreak is still going on.

# Examples

```julia
using Severity, Distributions
cases = [20, 30, 45, 60, 80]
deaths = [0, 0, 1, 2, 3]
known_outcomes(cases, deaths, Gamma(2.0, 1.0))
```
"""
module Severity

# Module-scope `using` and `import` statements live here, not in the
# included files.
# CensoredDistributions is loaded for the masses `delay_masses` gives a
# continuous delay, which come from double interval censoring it.
using CensoredDistributions: CensoredDistributions
using ComposableRecurrences: delay_masses
using Dates: Date, Day
using Distributions: Beta, Gamma, UnivariateDistribution
using PrecompileTools: @compile_workload, @setup_workload
using DocStringExtensions: @template, DOCSTRING, EXPORTS, IMPORTS,
    TYPEDEF, TYPEDFIELDS, TYPEDSIGNATURES

# Register the standard EpiAware docstring conventions before any
# docstrings are defined (see src/docstrings.jl).
include("docstrings.jl")

export known_outcomes, outcome_records
public OutcomeRecords

include("waiting.jl")
include("known_outcomes.jl")
include("outcome_records.jl")
include("precompile.jl")

end # module Severity
