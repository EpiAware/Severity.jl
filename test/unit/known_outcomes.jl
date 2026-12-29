@testsnippet Outbreak begin
    using Dates, Distributions, Random, StableRNGs
    const TO_DEATH = Gamma(4.0, 3.0)

    # People one at a time: the day of the case and the day of the death, or
    # `missing`. A case is at any time in its day.
    function outbreak(rng, risk, level, days)
        onset, death = Int[], Union{Missing, Int}[]
        for day in 1:days, _ in 1:rand(rng, Poisson(level(day)))
            time = day + rand(rng)
            push!(onset, day)
            dies = rand(rng) < risk
            died = floor(Int, time + rand(rng, TO_DEATH))
            push!(death, dies ? died : missing)
        end
        return onset, death
    end
    by_day(events, days) =
        [count(isequal(day), events) for day in 1:days]
    growing(day) = 4 * exp(0.08 * day)
end

@testitem "The cases with a known outcome match a sum by hand" setup = [
    Outbreak,
] begin
    cases = [3, 0, 10, 4, 25]
    deaths = [0, 0, 1, 0, 2]
    chance = [0.1, 0.2, 0.4, 0.3]
    # From the last day back: 25 cases on the day, 4 the day before, and so on.
    known = 25 * 0.1 + 4 * 0.3 + 10 * 0.7 + 0 * 1.0 + 3 * 1.0
    law = known_outcomes(cases, deaths, chance)
    @test collect(params(law)) ≈ [1 + 3, 1 + known - 3]
    law = known_outcomes(cases, deaths, chance; prior = Beta(2, 5))
    @test collect(params(law)) ≈ [2 + 3, 5 + known - 3]
    # A continuous delay, with the time in the day of the case averaged over.
    steps = 20_000
    times = ((1:steps) .- 0.5) ./ steps
    by_now = [mean(u -> cdf(TO_DEATH, ago + 1 - u), times) for ago in 4:-1:0]
    law = known_outcomes(cases, [0, 0, 0, 0, 0], TO_DEATH)
    @test law.β ≈ 1 + sum(cases .* by_now) rtol = 1.0e-6
    # The same delay for everyone.
    @test known_outcomes(cases, [0, 0, 0, 0, 0], [0.0, 0.0, 1.0]).β == 14
end

@testitem "The estimate is right while cases are rising" setup = [
    Outbreak,
] begin
    rng = StableRNG(1)
    for risk in (0.02, 0.3)
        inside, naive, estimates = 0, Float64[], Float64[]
        n = 400
        for _ in 1:n
            onset, death = outbreak(rng, risk, day -> 5growing(day), 45)
            cases, deaths = by_day(onset, 45), by_day(death, 45)
            law = known_outcomes(cases, deaths, TO_DEATH)
            inside += quantile(law, 0.05) <= risk <= quantile(law, 0.95)
            push!(naive, sum(deaths) / sum(cases))
            push!(estimates, mean(law))
        end
        @test mean(estimates) ≈ risk rtol = 0.05
        @test mean(naive) < 0.6 * risk
        # The interval is a little narrow for a high risk.
        @test 0.84 <= inside / n <= 0.94
    end
end

@testitem "known_outcomes printing, errors and types" setup = [
    Outbreak,
] begin
    cases, deaths = [5, 10, 20], [0, 1, 1]
    @test startswith(repr(known_outcomes()), "known_outcomes(; prior = Beta")
    @test known_outcomes(; prior = Beta(2, 2))(cases, deaths, [0.5, 0.5]) ==
        known_outcomes(cases, deaths, [0.5, 0.5]; prior = Beta(2, 2))
    @test_throws "same days" known_outcomes(cases, [1, 2], TO_DEATH)
    @test_throws "no days" known_outcomes(Int[], Int[], TO_DEATH)
    @test_throws "below 0" known_outcomes(cases, [0, 2, -1], TO_DEATH)
    @test_throws "other way round" known_outcomes(deaths, cases, TO_DEATH)
    @test_throws "a number for each day" known_outcomes(
        [5, missing, 3], [0, 1, 0], TO_DEATH
    )
    # More deaths than a delay this long allows.
    @test_throws "whose outcome would be known" known_outcomes(
        cases, deaths, Gamma(40.0, 1.0)
    )
    @test_throws "with no unknowns" known_outcomes(cases, deaths, "a delay")
    @test_throws "with no unknowns" known_outcomes(cases, deaths, () -> 1)
    @test_throws "sums to 1" known_outcomes(cases, deaths, [0.5, 0.2])
    @test_throws "`prior` is a `Beta`" known_outcomes(; prior = 0.1)
    @test_throws "`prior` is a `Beta`" known_outcomes(
        cases, deaths, TO_DEATH; prior = Normal()
    )
    @inferred known_outcomes(cases, deaths, [0.5, 0.5])
    @inferred known_outcomes(cases, [0, 0, 0], TO_DEATH)
end
