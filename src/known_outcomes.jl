@doc raw"""
Estimate the share of cases that die from daily counts, with no model to fit.

Deaths come after a delay, so they are set against the cases whose outcome would be known by now, and not against all cases.
With ``c_t`` cases on day ``t``, ``T`` the last day and ``F`` the chance that a death comes within a number of days, these are

```math
K = \sum_t c_t\, F(T - t).
```

With ``D`` deaths so far and a prior of ``\operatorname{Beta}(a, b)``, the share that die has the distribution

```math
\operatorname{Beta}(a + D,\; b + K - D).
```

This is the correction of [Nishiura and others (2009)](https://doi.org/10.1371/journal.pone.0006852), as in the R package [cfr](https://epiverse-trace.github.io/cfr/).

It assumes that:

- the delay is known, so the result says nothing of how uncertain it is;
- every case and death is counted, or the same share of each;
- the share does not change over time.

A case and its death are taken to be known to the day, with the case equally likely at any time in its day.

# Arguments
- `cases`: the number of cases on each day, every day in order.
- `deaths`: the number of deaths on each of the same days, by the day of the death.
- `to_death`: the delay from case to death, for those who die: a distribution in days, or a vector of the chance of each delay from 0 days.
  Without the three, the result is a function that waits for them.

# Keyword Arguments
- `prior`: a `Beta` for the share that die, before the data.

# Returns
A `Beta`, so `mean` gives the estimate and `quantile` an interval.

# Examples

Of 200 cases, half have had time to die, and 10 have.

```jldoctest
julia> using Severity, Distributions

julia> risk = known_outcomes([100, 100], [0, 10], [0.0, 1.0]);

julia> params(risk)
(11.0, 91.0)
```

Without data it waits for them.

```jldoctest
julia> using Severity, Distributions

julia> known_outcomes(; prior = Beta(1, 9))
known_outcomes(; prior = Beta(1.0, 9.0))
```

# See also
- [`outcome_records`](@ref): records of single cases, to estimate the delay as well.
"""
function known_outcomes(
        cases::AbstractVector{<:Real}, deaths::AbstractVector{<:Real},
        to_death; prior = Beta(1, 1)
    )
    _check_prior(prior)
    _check_counts(cases, deaths)
    shares = cumsum(_masses(to_death, length(cases)))
    known = sum(zip(cases, Iterators.reverse(shares))) do (count, share)
        count * share
    end
    died = sum(deaths)
    died <= known || throw(
        ArgumentError(
            "there are $died deaths, but only $(round(known; digits = 1)) " *
                "cases whose outcome would be known by now; check that the " *
                "delay is not too long and that earlier cases are counted, " *
                "or, with few cases, fit a model to `outcome_records`"
        )
    )
    return Beta(prior.α + died, prior.β + known - died)
end
function known_outcomes(; prior = Beta(1, 1))
    _check_prior(prior)
    return _Waiting(known_outcomes, (; prior))
end
function known_outcomes(cases, deaths, to_death; prior = Beta(1, 1))
    throw(
        ArgumentError(
            "`cases` and `deaths` hold a number for each day, with 0 for a " *
                "day with none; got a $(typeof(cases)) and a $(typeof(deaths))"
        )
    )
end

@doc raw"""
The chance of a death 0, 1, 2, ... days after the case, for `days` delays.
"""
function _masses(to_death::UnivariateDistribution, days)
    return delay_masses(to_death, days)
end
function _masses(to_death::AbstractVector{<:Real}, days)
    all(>=(0), to_death) && isapprox(sum(to_death), 1; atol = 1.0e-6) ||
        throw(
        ArgumentError(
            "a delay given as a vector holds the chance of each delay for " *
                "those who die, from 0 days, and sums to 1; got a sum of " *
                "$(sum(to_death))"
        )
    )
    return [get(to_death, i, zero(eltype(to_death))) for i in 1:days]
end
function _masses(to_death, days)
    throw(
        ArgumentError(
            "`known_outcomes` takes a delay to death with no unknowns, such " *
                "as `Gamma(4.0, 3.0)`; got a $(nameof(typeof(to_death))). To " *
                "estimate the delay as well, fit a model to `outcome_records`"
        )
    )
end

_check_prior(prior::Beta) = nothing
function _check_prior(prior)
    throw(
        ArgumentError(
            "`prior` is a `Beta`, such as `Beta(1, 1)`; got $(repr(prior))"
        )
    )
end

function _check_counts(cases, deaths)
    length(cases) == length(deaths) || throw(
        DimensionMismatch(
            "`cases` and `deaths` are for the same days; got " *
                "$(length(cases)) and $(length(deaths))"
        )
    )
    isempty(cases) && throw(ArgumentError("there are no days in `cases`"))
    all(>=(0), cases) && all(>=(0), deaths) ||
        throw(ArgumentError("a count is below 0"))
    sum(deaths) <= sum(cases) || throw(
        ArgumentError(
            "there are more deaths ($(sum(deaths))) than cases " *
                "($(sum(cases))); are the two the other way round?"
        )
    )
    return nothing
end
