# # [The risk of death from a line list](@id records)
#
# With a row for each person, the delay to death can be estimated along with the
# share that die.
# This tutorial does so for two age groups, while many cases have no outcome yet.
#
# This page also uses ComposedDistributions and Distributions, Optim, ForwardDiff
# and ADTypes for the fit, and AlgebraOfGraphics and CairoMakie for the plot.

using Severity, ComposedDistributions, Distributions, Dates, Random
using Optim, ForwardDiff
using ADTypes: AutoForwardDiff
using AlgebraOfGraphics, CairoMakie

# ## A line list
#
# The line list is made up, so that the estimates can be checked.
# Cases double every ten days.
# One in twenty of the young die and one in four of the old, about 12 days after
# their onset.

rng = Xoshiro(3)
true_risk = Dict("young" => 0.05, "old" => 0.25)
to_death, to_recovery = Gamma(4.0, 3.0), LogNormal(2.6, 0.4)
day_one, today = Date(2026, 3, 1), Date(2026, 4, 19)

onset, age = Date[], String[]
died, recovered = Union{Missing, Date}[], Union{Missing, Date}[]
for day in day_one:Day(1):today
    n = rand(rng, Poisson(6 * 2^((day - day_one).value / 10)))
    for _ in 1:n
        group = rand(rng) < 0.6 ? "young" : "old"
        dies = rand(rng) < true_risk[group]
        delay = rand(rng, dies ? to_death : to_recovery)
        outcome = day + Day(floor(Int, rand(rng) + delay))
        push!(onset, day)
        push!(age, group)
        push!(died, dies ? outcome : missing)
        push!(recovered, dies ? missing : outcome)
    end
end

# ## The records
#
# `outcome_records` turns the columns of dates into records.
# Outcomes after `today` are not known yet, and those cases are kept as having no
# outcome so far.

groups = outcome_records(
    onset; death = died, recover = recovered, today, by = age
)
groups["old"]

# ## The model
#
# `resolve` from ComposedDistributions says that a case ends in one of two ways,
# each with a delay of its own.
# `logpdf` scores the records, and a case with no outcome counts as one that has
# not had it yet.
# The delays are the same for both groups, and the share that die is not.

share(x) = 1 / (1 + exp(-x))
function model(θ, risk)
    return resolve(
        :death => (Gamma(exp(θ[1]), exp(θ[2])), risk),
        :recover => LogNormal(θ[3], exp(θ[4]))
    )
end

start = [1.0, 1.0, 2.0, -0.5, -2.0, -2.0]
names = ["young", "old"]
data_by_age = [
    ComposedDistributions.group_records(model(start, 0.1), groups[name])
        for name in names
]
function score(θ)
    return -sum(1:2) do i
        logpdf(model(θ, share(θ[4 + i])), data_by_age[i])
    end
end

# `group_records` sorts the records once, so that each step of the fit is quicker.
# The best parameters are those with the lowest `score`.

θ = Optim.minimizer(
    optimize(score, start, LBFGS(); autodiff = AutoForwardDiff())
)
fitted_risk = share.(θ[5:6])

# ## The share that die
#
# Next to the fitted shares are two that are often used: deaths divided by all
# cases, and by the cases with an outcome.

deaths = [count(r -> !ismissing(r.death), groups[name]) for name in names]
recoveries = [
    count(r -> !ismissing(r.recover), groups[name]) for name in names
]
ended = deaths .+ recoveries
all_cases = [length(groups[name]) for name in names]
ways = ["All cases", "Cases with an outcome", "Fitted"]
estimates = (;
    way = repeat(ways; inner = 2), age = repeat(names; outer = 3),
    risk = [deaths ./ all_cases; deaths ./ ended; fitted_risk],
)
truth = (; age = names, risk = [true_risk[name] for name in names])
panels = mapping(col = :age => sorter(names))
points = data(estimates) * mapping(:way => sorter(ways), :risk) *
    visual(Scatter, markersize = 14)
lines = data(truth) * mapping(:risk) * visual(HLines, linestyle = :dash)
draw(
    (points + lines) * panels;
    axis = (
        xlabel = "", ylabel = "Share that die",
        xticklabelrotation = pi / 6,
        limits = (nothing, (0, nothing)),
    )
)

# Dividing by all cases gives far too low a share, as most are recent.
# Dividing by the cases with an outcome does well here, as deaths and recoveries
# take about as long as each other, and is off where they do not.
# The fitted share is close to the truth, the dashed line, in both groups.
#
# The fit also gives the delay to death, whose mean is close to the true 12 days.

round(mean(Gamma(exp(θ[1]), exp(θ[2]))); digits = 1)

# ## With no recoveries
#
# Many line lists only have deaths.
# Leave out `recover`, and the records say how to score them.

outcome_records(onset; death = died, today)

# ## Related work
#
# [cfrnow](https://github.com/epiforecasts/cfrnow) fits a delay and the share that
# die together in R.
# [cfr](https://epiverse-trace.github.io/cfr/) is for daily counts, as
# [`known_outcomes`](@ref) is here.
