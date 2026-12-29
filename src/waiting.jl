@doc raw"""
A part of an estimate that waits for its data, as `known_outcomes()` does for cases, deaths and a delay.
Calling it with the data calls `part` with them and `options`.
"""
struct _Waiting{F, O <: NamedTuple} <: Function
    "The function that builds the part."
    part::F
    "The keywords it was given."
    options::O
end
(w::_Waiting)(data...) = w.part(data...; w.options...)

# As the call that builds it.
function Base.show(io::IO, w::_Waiting)
    given = ["$name = $(repr(value))" for (name, value) in pairs(w.options)]
    return print(io, nameof(w.part), "(; ", join(given, ", "), ")")
end
Base.show(io::IO, ::MIME"text/plain", w::_Waiting) = show(io, w)
