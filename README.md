# Severity <picture><source media="(prefers-color-scheme: dark)" srcset="docs/src/assets/logo-dark.svg"><img src="docs/src/assets/logo.svg" width="150" alt="Severity logo" align="right"></picture>

<!-- badges:start -->
| **Documentation** | **Build Status** | **Code Quality** | **License & DOI** | **Downloads** |
|:-----------------:|:----------------:|:----------------:|:-----------------:|:-------------:|
| [![Stable](https://img.shields.io/badge/docs-stable-blue.svg)](https://severity.epiaware.org/stable/) [![Dev](https://img.shields.io/badge/docs-dev-blue.svg)](https://severity.epiaware.org/dev/) | [![Test](https://github.com/EpiAware/Severity.jl/actions/workflows/test.yaml/badge.svg?branch=main)](https://github.com/EpiAware/Severity.jl/actions/workflows/test.yaml) [![codecov](https://codecov.io/gh/EpiAware/Severity.jl/graph/badge.svg)](https://codecov.io/gh/EpiAware/Severity.jl) [![AD](https://github.com/EpiAware/Severity.jl/actions/workflows/ad.yaml/badge.svg?branch=main)](https://github.com/EpiAware/Severity.jl/actions/workflows/ad.yaml) | [![code style: runic](https://img.shields.io/badge/code_style-%E1%9A%B1%E1%9A%A2%E1%9A%BE%E1%9B%81%E1%9A%B2-black)](https://github.com/fredrikekre/Runic.jl) [![Aqua QA](https://raw.githubusercontent.com/JuliaTesting/Aqua.jl/master/badge.svg)](https://github.com/JuliaTesting/Aqua.jl) [![JET](https://img.shields.io/badge/%E2%9C%88%EF%B8%8F%20tested%20with%20-%20JET.jl%20-%20red)](https://github.com/aviatesk/JET.jl) | [![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT) | [![Downloads](https://img.shields.io/badge/dynamic/json?url=http%3A%2F%2Fjuliapkgstats.com%2Fapi%2Fv1%2Ftotal_downloads%2FSeverity&query=total_requests&label=Downloads)](https://juliapkgstats.com/pkg/Severity) [![Downloads](https://img.shields.io/badge/dynamic/json?url=http%3A%2F%2Fjuliapkgstats.com%2Fapi%2Fv1%2Fmonthly_downloads%2FSeverity&query=total_requests&suffix=%2Fmonth&label=Downloads)](https://juliapkgstats.com/pkg/Severity) |

| ForwardDiff | ReverseDiff (tape) | ReverseDiff (compiled) | Enzyme forward | Enzyme reverse | Mooncake reverse | Mooncake forward |
|:---:|:---:|:---:|:---:|:---:|:---:|:---:|
| [![cov ForwardDiff](https://codecov.io/gh/EpiAware/Severity.jl/graph/badge.svg?flag=ad-forwarddiff)](https://app.codecov.io/gh/EpiAware/Severity.jl?flags%5B0%5D=ad-forwarddiff) | [![cov ReverseDiff](https://codecov.io/gh/EpiAware/Severity.jl/graph/badge.svg?flag=ad-reversediff)](https://app.codecov.io/gh/EpiAware/Severity.jl?flags%5B0%5D=ad-reversediff) | [![cov ReverseDiff compiled](https://codecov.io/gh/EpiAware/Severity.jl/graph/badge.svg?flag=ad-reversediff-compiled)](https://app.codecov.io/gh/EpiAware/Severity.jl?flags%5B0%5D=ad-reversediff-compiled) | [![cov Enzyme forward](https://codecov.io/gh/EpiAware/Severity.jl/graph/badge.svg?flag=ad-enzyme-forward)](https://app.codecov.io/gh/EpiAware/Severity.jl?flags%5B0%5D=ad-enzyme-forward) | [![cov Enzyme reverse](https://codecov.io/gh/EpiAware/Severity.jl/graph/badge.svg?flag=ad-enzyme-reverse)](https://app.codecov.io/gh/EpiAware/Severity.jl?flags%5B0%5D=ad-enzyme-reverse) | [![cov Mooncake reverse](https://codecov.io/gh/EpiAware/Severity.jl/graph/badge.svg?flag=ad-mooncake-reverse)](https://app.codecov.io/gh/EpiAware/Severity.jl?flags%5B0%5D=ad-mooncake-reverse) | [![cov Mooncake forward](https://codecov.io/gh/EpiAware/Severity.jl/graph/badge.svg?flag=ad-mooncake-forward)](https://app.codecov.io/gh/EpiAware/Severity.jl?flags%5B0%5D=ad-mooncake-forward) |
<!-- badges:end -->

Estimate the share of cases that end in death, or another severe outcome, while an outbreak is still going on.

## Why Severity?

- Deaths come after a delay, so dividing deaths by cases gives too low a share while cases are rising.
- Keeping only the cases whose outcome is known can be wrong in either direction, as deaths and recoveries take different times.
- Correcting for this takes the delay from a case to its outcome, which is itself uncertain early on.
- An estimate of severity should start from sensible defaults, with every part open to change and nothing hidden.

## Installation

The example below also uses Distributions, and AlgebraOfGraphics and CairoMakie for the plot.
With Julia 1.13 or later:

```julia
using Pkg
Pkg.add(url = "https://github.com/EpiAware/Severity.jl")
Pkg.add(["Distributions", "AlgebraOfGraphics", "CairoMakie"])
```

With Julia 1.12, or to run the tutorial, clone the repository and use its docs environment, which has every package that they load:

```sh
git clone https://github.com/EpiAware/Severity.jl
cd Severity.jl
julia --project=docs -e 'using Pkg; Pkg.instantiate()'
julia --project=docs
```

## Getting started

Take the number of cases and deaths on each day of a growing outbreak, made up here so that one case in ten dies, about 12 days later.

```julia
using Severity, Distributions, Random

rng = Xoshiro(1)
to_death = Gamma(4.0, 3.0)
cases = [round(Int, 5 * exp(0.08 * day)) for day in 1:50]
deaths = zeros(Int, 50)
for day in 1:50, _ in 1:rand(rng, Binomial(cases[day], 0.1))
    died = day + floor(Int, rand(rng) + rand(rng, to_death))
    died <= 50 && (deaths[died] += 1)
end
```

`known_outcomes` sets the deaths against the cases that have had time to die, and gives a distribution for the share that do.

```julia
risk = known_outcomes(cases, deaths, to_death)
```

Do the same on each day of the outbreak, next to deaths divided by cases.

```julia
using AlgebraOfGraphics, CairoMakie

on = 25:50
risks = [known_outcomes(cases[1:t], deaths[1:t], to_death) for t in on]
simple = [sum(deaths[1:t]) / sum(cases[1:t]) for t in on]
low, high = quantile.(risks, 0.05), quantile.(risks, 0.95)
band = data((; on, low, high)) * mapping(:on, :low, :high) *
    visual(Band, color = (:steelblue, 0.5))
line = data((; on, simple)) * mapping(:on, :simple) * visual(Lines)
truth = mapping([0.1]) * visual(HLines, linestyle = :dash)
draw(
    band + line + truth;
    axis = (xlabel = "Day of the outbreak", ylabel = "Share that die")
)
```

The band is the 90% interval, which settles around the true share, the dashed line.
Deaths divided by cases, the solid line, stays far below it, as most cases are recent.

If your data have a row for each person, `outcome_records` turns the dates into records for a model that estimates the delay as well, as in the [tutorial](https://severity.epiaware.org/dev/tutorials/records).

## Related packages

- [ComposedDistributions.jl](https://composeddistributions.epiaware.org/dev/) scores the records, with `resolve` for cases that end in one of several outcomes.
- [CensoredDistributions.jl](https://censoreddistributions.epiaware.org/stable/) allows for cases and outcomes known only to the day.
- [cfr](https://epiverse-trace.github.io/cfr/) is the R package for this estimate from daily counts, by Pratik Gupte, Adam Kucharski, Tim Russell and others.
- [cfrnow](https://github.com/epiforecasts/cfrnow) is an R package that fits the delay and the share that die together.

## Where to learn more

- [Nishiura and others (2009)](https://doi.org/10.1371/journal.pone.0006852) set out the correction for the delay to death.
- [GitHub Repository](https://github.com/EpiAware/Severity.jl)

<!-- standard-sections:start -->
<!-- MANAGED by EpiAwarePackageTools.scaffold — do not edit between the
     markers. These standard sections are re-rendered on every update;
     edit the package-owned sections outside them, or CITATION.cff. -->

## Contributing

We welcome contributions and new contributors!
Please open an issue or pull request on [GitHub](https://github.com/EpiAware/Severity.jl).
This package follows [ColPrac](https://github.com/SciML/ColPrac) and is formatted with [Runic](https://github.com/fredrikekre/Runic.jl).

## How to cite

If you use Severity in your work, please cite it.
Citation metadata lives in `CITATION.cff` in the repository root, which GitHub renders as a "Cite this repository" button on the [repository page](https://github.com/EpiAware/Severity.jl).

## Code of conduct

Please note that the Severity project is released with a [Contributor Code of Conduct](https://github.com/EpiAware/.github/blob/main/CODE_OF_CONDUCT.md).
By contributing, you agree to abide by its terms.
<!-- standard-sections:end -->
