@doc raw"""
Estimates of the share of cases that end in death, or another severe outcome,
while an outbreak is still going on.

# Examples

```julia
using Severity
```
"""
module Severity

# Module-scope `using` and `import` statements live here, not in the
# included files.
using DocStringExtensions: @template, DOCSTRING, EXPORTS, IMPORTS,
    TYPEDEF, TYPEDFIELDS, TYPEDSIGNATURES

# Register the standard EpiAware docstring conventions before any
# docstrings are defined (see src/docstrings.jl).
include("docstrings.jl")

end # module Severity
