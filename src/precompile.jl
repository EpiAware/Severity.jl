# Compile an estimate from a small data set when the package is precompiled, so
# that the first one runs quickly.
@setup_workload begin
    cases = fill(20, 30)
    deaths = [zeros(Int, 20); fill(1, 10)]
    onset = Date(2026, 1, 1) .+ Day.(0:9)
    died = [day > 5 ? missing : onset[day] + Day(4) for day in 1:10]
    @compile_workload begin
        known_outcomes(cases, deaths, Gamma(4.0, 3.0))
        sprint(show, known_outcomes())
        records = outcome_records(onset; death = died, today = last(onset))
        sprint(show, records)
    end
end
