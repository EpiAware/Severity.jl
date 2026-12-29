@testsnippet LineList begin
    using ComposedDistributions, Dates, Distributions
    const DAY1 = Date(2026, 3, 1)
    day(n) = DAY1 + Day(n - 1)
    onset = day.([1, 3, 4, 4, 6, 9])
    died = [day(8), missing, day(4), missing, missing, day(15)]
    recovered = [missing, day(10), missing, missing, day(12), missing]
end

@testitem "Records hold the dates of each case" setup = [LineList] begin
    records = outcome_records(
        onset; death = died, recover = recovered, today = day(11)
    )
    @test records isa AbstractVector
    @test [r.origin for r in records] == [0, 2, 3, 3, 5, 8]
    # What comes after day 11 is not known yet.
    @test isequal(
        [r.death for r in records], [7, missing, 3, missing, missing, missing]
    )
    @test isequal(
        [r.recover for r in records],
        [missing, 9, missing, missing, missing, missing]
    )
    @test all(r -> r.interval == 1 && r.obs_time == 11, records)
    @test records.start == day(1)
    # As they stood then: an earlier date is the same as having only the past.
    early = outcome_records(
        onset; death = died, recover = recovered, today = day(5)
    )
    @test length(early) == 4
    past(dates) = [
        ismissing(d) || d > day(5) ? missing : d for d in dates[1:4]
    ]
    @test isequal(
        collect(early),
        collect(
            outcome_records(
                onset[1:4]; death = past(died), recover = past(recovered),
                today = day(5)
            )
        )
    )
end

@testitem "The score matches an integral by hand" setup = [LineList] begin
    # A case is at any time in its day, and so is an outcome.
    steps = 4_000
    times = ((1:steps) .- 0.5) ./ steps
    by(delay, days) = mean(u -> cdf(delay, days - u), times)
    on(delay, days) = by(delay, days + 1) - by(delay, days)
    to_death, to_recovery, risk = Gamma(4.0, 1.5), LogNormal(2.0, 0.4), 0.3
    records = outcome_records(
        onset; death = died, recover = recovered, today = day(11)
    )
    both = resolve(:death => (to_death, risk), :recover => to_recovery)
    open(from) = 1 - risk * by(to_death, 12 - from) -
        (1 - risk) * by(to_recovery, 12 - from)
    by_hand = log(risk * on(to_death, 7)) +
        log((1 - risk) * on(to_recovery, 7)) + log(risk * on(to_death, 0)) +
        log(open(4)) + log(open(6)) + log(open(9))
    @test logpdf(both, records) ≈ by_hand rtol = 1.0e-5
    grouped = ComposedDistributions.group_records(both, records)
    @test logpdf(both, grouped) ≈ logpdf(both, records)

    # Deaths alone, scored in the way that is printed.
    alone = outcome_records(onset; death = died, today = day(11))
    @test occursin(
        "resolve(:death => (delay, risk), :recover => no_event())", repr(alone)
    )
    model = resolve(:death => (to_death, risk), :recover => no_event())
    still_open(from) = log(1 - risk * by(to_death, 12 - from))
    by_hand = log(risk * on(to_death, 7)) + log(risk * on(to_death, 0)) +
        sum(still_open, (3, 4, 6, 9))
    @test logpdf(model, alone) ≈ by_hand rtol = 1.0e-5
end

@testitem "Cases that can't be used are left out and counted" setup = [
    LineList,
] begin
    cases = [missing, day(3), day(5), day(6), day(30)]
    deaths = [day(4), day(2), day(8), missing, missing]
    recoveries = [missing, missing, day(9), missing, missing]
    records = outcome_records(
        cases; death = deaths, recover = recoveries, today = day(20)
    )
    @test length(records) == 1
    @test records.left_out ==
        (no_date = 1, before_case = 1, several_outcomes = 1)
    shown = repr("text/plain", records)
    @test occursin("1 case known to 2026-03-20, 0 with `death`", shown)
    @test occursin("1 with no outcome yet; left out 1 with no case date", shown)
    @test !occursin("no_event()", shown)
    # With both outcomes seen there is nothing to suggest.
    full = outcome_records(
        onset; death = died, recover = recovered, today = day(20)
    )
    @test !occursin("no_event()", repr(full))
    @test !occursin("left out", repr(full))
end

@testitem "Each group has its own records" setup = [LineList] begin
    ages = ["old", "young", "old", "young", "young", "old"]
    today = day(20)
    groups = outcome_records(
        onset; death = died, recover = recovered, today, by = ages
    )
    @test groups isa Dict
    @test Set(keys(groups)) == Set(ages)
    all_records = outcome_records(
        onset; death = died, recover = recovered, today
    )
    for age in ("old", "young")
        # The times of every group count from the same date.
        @test groups[age].start == day(1)
        @test isequal(collect(groups[age]), all_records[ages .== age])
    end
end

@testitem "outcome_records errors and types" setup = [LineList] begin
    today = day(20)
    @test_throws "last date that outcomes" outcome_records(
        onset; death = died, today = 20
    )
    @test_throws "such as `death = died`" outcome_records(onset; today)
    @test_throws "`death` has 2 dates for 6" outcome_records(
        onset; death = died[1:2], today
    )
    @test_throws "`cases` holds a date" outcome_records(
        [1, 2]; death = [missing, missing], today
    )
    @test_throws "`death` holds a date" outcome_records(
        onset; death = trues(6), today
    )
    @test_throws "another name" outcome_records(onset; origin = died, today)
    @test_throws "a group for each case" outcome_records(
        onset; death = died, today, by = :age
    )
    @test_throws "a group for each case" outcome_records(
        onset; death = died, today, by = [1, 2]
    )
    @test_throws "no cases with a date" outcome_records(
        onset; death = died, today = Date(2020, 1, 1)
    )
    records = outcome_records(onset; death = died, today)
    @test isconcretetype(eltype(records))
    @inferred outcome_records(onset; death = died, today)
end
