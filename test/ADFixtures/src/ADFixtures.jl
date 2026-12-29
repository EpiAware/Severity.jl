# PACKAGE-OWNED — scaffold writes this once and never overwrites it.
#
# AD-fixture registry implementing the EpiAwarePackageTools `ADRegistry`
# contract: scenarios (each with a ForwardDiff reference), a backend list,
# and broken/skip bookkeeping, consumed by the shared harness
# (`test/ad/setup.jl`).
module ADFixtures

using ADTypes: AutoForwardDiff, AutoReverseDiff, AutoEnzyme, AutoMooncake,
    AutoMooncakeForward
using DifferentiationInterface: DifferentiationInterface
import DifferentiationInterfaceTest as DIT
import ForwardDiff, ReverseDiff, Enzyme, Mooncake
using ComposedDistributions: ComposedDistributions, no_event, resolve
using Dates: Date, Day
using Distributions: Gamma, LogNormal, logpdf
using Severity: outcome_records

export scenarios, backends, broken_scenario_names,
    backend_broken_scenarios, backend_skip_scenarios, reference_skip_scenarios

# ForwardDiff reference gradient for a scenario function.
function _reference(f, θ, contexts)
    return DifferentiationInterface.gradient(
        f, AutoForwardDiff(), θ, contexts...
    )
end

# A line list with deaths, recoveries and cases with no outcome yet.
const ONSET = [Date(2026, 3, 1) + Day(3i % 20) for i in 1:40]
const DIED = [i % 5 == 0 ? ONSET[i] + Day(3 + i % 9) : missing for i in 1:40]
const RECOVERED = [
    i % 5 in (1, 2) ? ONSET[i] + Day(5 + i % 11) : missing for i in 1:40
]
const TODAY = Date(2026, 3, 25)
_share(x) = 1 / (1 + exp(-x))

function _both(θ)
    return resolve(
        :death => (Gamma(exp(θ[1]), exp(θ[2])), _share(θ[3])),
        :recover => LogNormal(θ[4], exp(θ[5]))
    )
end
function _deaths_alone(θ)
    return resolve(
        :death => (Gamma(exp(θ[1]), exp(θ[2])), _share(θ[3])),
        :recover => no_event()
    )
end
const START = [1.2, 0.8, -1.0, 2.0, -0.7]
const BOTH = ComposedDistributions.group_records(
    _both(START),
    outcome_records(ONSET; death = DIED, recover = RECOVERED, today = TODAY)
)
const DEATHS = ComposedDistributions.group_records(
    _deaths_alone(START), outcome_records(ONSET; death = DIED, today = TODAY)
)

# Both delays and the risk of death.
_everything(θ) = logpdf(_both(θ), BOTH)
# The delay to death and the risk, with no recoveries seen.
_no_recoveries(θ) = logpdf(_deaths_alone(θ), DEATHS)
# The risk alone, with a delay that is known.
function _risk_alone(θ)
    model = resolve(
        :death => (Gamma(4.0, 2.0), _share(θ[1])), :recover => no_event()
    )
    return logpdf(model, DEATHS)
end

@doc raw"""
    scenarios(; with_reference = false, category = :marginal)

The AD gradient scenarios. Each is a `DIT.Scenario{:gradient, :out}` whose
`res1` carries a ForwardDiff reference when `with_reference = true`.
"""
function scenarios(; with_reference::Bool = false, category::Symbol = :marginal)
    out = DIT.Scenario{:gradient, :out}[]
    category === :marginal || return out
    for (name, f, θ) in (
            ("every parameter at once", _everything, START),
            ("deaths and no recoveries", _no_recoveries, START[1:3]),
            ("risk alone", _risk_alone, START[3:3]),
        )
        push!(
            out,
            DIT.Scenario{:gradient, :out}(
                f, θ; name,
                res1 = with_reference ? _reference(f, θ, ()) : nothing
            )
        )
    end
    return out
end

@doc raw"""
    backends()

The AD backends to test, as `(; name, backend)` named tuples. Seeded to match
every backend `test/ad/scenarios.jl` emits a testitem for, so a fresh package
passes its AD suite out of the box; trim to the subset the package actually
supports.
"""
function backends()
    return [
        (name = "ForwardDiff", backend = AutoForwardDiff()),
        (
            name = "ReverseDiff (tape)",
            backend = AutoReverseDiff(compile = false),
        ),
        (
            name = "ReverseDiff (compiled)",
            backend = AutoReverseDiff(compile = true),
        ),
        (name = "Enzyme forward", backend = AutoEnzyme(mode = Enzyme.Forward)),
        (name = "Enzyme reverse", backend = AutoEnzyme(mode = Enzyme.Reverse)),
        (name = "Mooncake reverse", backend = AutoMooncake(config = nothing)),
        (name = "Mooncake forward", backend = AutoMooncakeForward()),
    ]
end

@doc raw"""
Scenarios broken on every backend, as `name => reason`.

Every entry states its cause, and a scenario that starts passing fails the
suite until it is removed from here.
"""
broken_scenario_names() = Dict{String, String}()

@doc raw"""
Per-backend broken scenarios, as `backend => Dict(scenario => reason)`, for
example `Dict("Enzyme reverse" => Dict("AR" => "needs runtime activity"))`.
"""
backend_broken_scenarios() = Dict{String, Dict{String, String}}()

@doc raw"""
Per-backend scenarios too unstable to run at all, in the same shape, with the
reason each cannot run.
"""
backend_skip_scenarios() = Dict{String, Dict{String, String}}()

# Optional, so it is not defined here: define `benchmark_scenario_names()` in
# this module to return the scenario names the docs benchmark page measures,
# when the full registry makes that build too slow. The managed page reads it
# when it exists.

@doc raw"""
Scenarios whose ForwardDiff reference is not cross-checked against finite
differences (non-smooth ones), as `name => reason`.
"""
reference_skip_scenarios() = Dict{String, String}()

end # module ADFixtures
