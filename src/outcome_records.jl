@doc raw"""
Records of single cases and their outcomes, as [`outcome_records`](@ref) gives them.

It is a vector of the records that ComposedDistributions scores with `logpdf`.
Times are in days from the first case.

# Fields
- `records`: the records.
- `start`: the date that times count from.
- `today`: the last date that outcomes are known for.
- `left_out`: how many cases are not in the records, by reason: `no_date`, `before_case` and `several_outcomes`.

# Examples

```jldoctest
julia> using Severity, Dates

julia> records = outcome_records(
           [Date(2026, 1, 5)]; death = [Date(2026, 1, 9)],
           today = Date(2026, 1, 20));

julia> records.start
2026-01-05
```
"""
struct OutcomeRecords{R <: NamedTuple, L <: NamedTuple} <: AbstractVector{R}
    "The records, one for each case."
    records::Vector{R}
    "The date that times count from."
    start::Date
    "The last date that outcomes are known for."
    today::Date
    "How many cases are left out, for each reason."
    left_out::L
end

Base.size(r::OutcomeRecords) = size(r.records)
Base.@propagate_inbounds Base.getindex(r::OutcomeRecords, i::Int) = r.records[i]

function Base.show(io::IO, r::OutcomeRecords)
    outcomes = _outcomes(eltype(r))
    seen = [count(x -> !ismissing(x[name]), r) for name in outcomes]
    parts = ["$n with `$name`" for (name, n) in zip(outcomes, seen)]
    push!(parts, "$(length(r) - sum(seen)) with no outcome yet")
    print(
        io, "OutcomeRecords: ", length(r),
        length(r) == 1 ? " case" : " cases", " known to ", r.today, ", ",
        join(parts, ", ")
    )
    left = ["$n $(_REASONS[name])" for (name, n) in pairs(r.left_out) if n > 0]
    isempty(left) || print(io, "; left out ", join(left, ", "))
    if count(>(0), seen) == 1
        only_one = outcomes[findfirst(>(0), seen)]
        other = findfirst(==(0), seen)
        name = other === nothing ? :recover : outcomes[other]
        print(
            io, "; as only `$only_one` is seen, score them with ",
            "`resolve(:$only_one => (delay, risk), :$name => no_event())`"
        )
    end
    return nothing
end
Base.show(io::IO, ::MIME"text/plain", r::OutcomeRecords) = show(io, r)

const _REASONS = (
    no_date = "with no case date",
    before_case = "with an outcome before the case",
    several_outcomes = "with more than one outcome",
)
const _FIXED_FIELDS = (:origin, :interval, :obs_time)
_outcomes(::Type{<:NamedTuple{K}}) where {K} =
    filter(name -> name ∉ _FIXED_FIELDS, K)

@doc raw"""
Turn columns of dates into records that ComposedDistributions scores.

Each case has the date it began and the date of its outcome, if there has been one by `today`.
A case with no outcome yet is kept, as leaving it out or counting it as a survivor gives the wrong share.
The records say that dates are known to the day, and that follow-up ends with `today`.

# Arguments
- `cases`: the date of each case, such as its onset.

# Keyword Arguments
- `today`: the last date that outcomes are known for.
  Cases and outcomes after it are ignored, so an earlier `today` gives the records as they stood then.
- `by`: a group for each case, such as its age group.
- Any other keyword is an outcome, with its date for each case and `missing` where there is none: `death = died, recover = recovered`.
  Give them the names used in `resolve`.
  A case known to have died on an unknown date can't be told from one with no outcome, so leave it out first.

# Returns
A [`Severity.OutcomeRecords`](@ref), which works as a vector of records.
It prints how many cases have each outcome, and how many it left out: those with no case date, an outcome before the case, or more than one outcome.
With `by`, it is a `Dict` with the records of each group.

# Examples

Three cases, of whom one has died and one has no outcome yet.

```jldoctest
julia> using Severity, ComposedDistributions, Distributions, Dates

julia> onset = Date(2026, 1, 1) .+ Day.([0, 2, 5]);

julia> died = [Date(2026, 1, 9), missing, missing];

julia> recovered = [missing, Date(2026, 1, 12), missing];

julia> records = outcome_records(
           onset; death = died, recover = recovered, today = Date(2026, 1, 14))
OutcomeRecords: 3 cases known to 2026-01-14, 1 with `death`, 1 with `recover`, 1 with no outcome yet

julia> model = resolve(
           :death => (Gamma(4.0, 3.0), 0.3), :recover => Gamma(5.0, 2.0));

julia> logpdf(model, records) ≈ sum(record -> logpdf(model, record), records)
true
```

With no recoveries, it says how to score what there is.

```jldoctest
julia> using Severity, Dates

julia> outcome_records(
           [Date(2026, 1, 1), Date(2026, 1, 3)];
           death = [Date(2026, 1, 9), missing], today = Date(2026, 1, 14))
OutcomeRecords: 2 cases known to 2026-01-14, 1 with `death`, 1 with no outcome yet; as only `death` is seen, score them with `resolve(:death => (delay, risk), :recover => no_event())`
```

# See also
- [`known_outcomes`](@ref): an estimate from daily counts, with a delay that is known.
- `ComposedDistributions.group_records`: sort the records once before a fit, for speed.
"""
function outcome_records(
        cases::AbstractVector; today, by = nothing, outcomes...
    )
    _check_columns(cases, today, values(outcomes))
    dates = values(outcomes)
    return _by_group(by, cases) do rows
        _records(cases, dates, today, rows)
    end
end

_by_group(build::F, ::Nothing, cases) where {F} = build(eachindex(cases))
function _by_group(build::F, by::AbstractVector, cases) where {F}
    length(by) == length(cases) || throw(
        DimensionMismatch(
            "`by` has a group for each case; got $(length(by)) for " *
                "$(length(cases)) cases"
        )
    )
    return Dict(
        group => build(findall(isequal(group), by)) for group in unique(by)
    )
end
function _by_group(build, by, cases)
    throw(
        ArgumentError(
            "`by` is a vector with a group for each case; got $(repr(by))"
        )
    )
end

function _records(cases, dates::NamedTuple{K}, today, rows) where {K}
    T = Union{Missing, Float64}
    R = NamedTuple{
        (:origin, K..., :interval, :obs_time),
        Tuple{Float64, ntuple(_ -> T, Val(length(K)))..., Float64, Float64},
    }
    start = _first_case(cases, today)
    since(date) = Float64((date - start).value)
    records = R[]
    no_date = before_case = several_outcomes = 0
    for i in rows
        case = cases[i]
        if ismissing(case)
            no_date += 1
            continue
        end
        case <= today || continue
        seen = map(dates) do column
            date = column[i]
            ismissing(date) || date > today ? missing : date
        end
        if any(date -> !ismissing(date) && date < case, seen)
            before_case += 1
        elseif count(!ismissing, seen) > 1
            several_outcomes += 1
        else
            times = map(date -> ismissing(date) ? missing : since(date), seen)
            # What happens on a day is known by the end of it.
            push!(
                records,
                R((since(case), times..., 1.0, since(today) + 1))
            )
        end
    end
    left_out = (; no_date, before_case, several_outcomes)
    return OutcomeRecords(records, start, today, left_out)
end

function _first_case(cases, today)
    known = Iterators.filter(day -> !ismissing(day) && day <= today, cases)
    isempty(known) && throw(
        ArgumentError("there are no cases with a date by $today")
    )
    return minimum(known)::Date
end

function _check_columns(cases, today, dates)
    today isa Date || throw(
        ArgumentError(
            "`today` is the last date that outcomes are known for, such as " *
                "`Date(2026, 2, 1)`; got $(repr(today))"
        )
    )
    isempty(dates) && throw(
        ArgumentError(
            "give the date of an outcome for each case, such as " *
                "`death = died`, with `missing` where there is none"
        )
    )
    for name in _FIXED_FIELDS
        haskey(dates, name) && throw(
            ArgumentError(
                "`$name` is a field that every record has, so give the " *
                    "outcome another name"
            )
        )
    end
    for (name, column) in pairs((; cases, dates...))
        column isa AbstractVector && eltype(column) <: Union{Missing, Date} ||
            throw(
            ArgumentError(
                "`$name` holds a date for each case, such as " *
                    "`Date.($name)`; got a $(typeof(column))"
            )
        )
        length(column) == length(cases) || throw(
            DimensionMismatch(
                "`$name` has $(length(column)) dates for $(length(cases)) " *
                    "cases"
            )
        )
    end
    return nothing
end
