---- MODULE BadSelf_TTrace_1798180212 ----
EXTENDS Sequences, TLCExt, Toolbox, BadSelf, Naturals, TLC

_expression ==
    LET BadSelf_TEExpression == INSTANCE BadSelf_TEExpression
    IN BadSelf_TEExpression!expression
----

_trace ==
    LET BadSelf_TETrace == INSTANCE BadSelf_TETrace
    IN BadSelf_TETrace!trace
----

_inv ==
    ~(
        TLCGet("level") = Len(_TETrace)
        /\
        at = (0)
        /\
        record = (<<[kind |-> "made", party |-> "owner", art |-> "request", version |-> 0], [kind |-> "made", party |-> "author", art |-> "design", version |-> 0], [kind |-> "judged", party |-> "author", art |-> "design", standard |-> "request", step |-> 2, value |-> "approve", version |-> 0], [kind |-> "ended", complete |-> FALSE]>>)
    )
----

_init ==
    /\ at = _TETrace[1].at
    /\ record = _TETrace[1].record
----

_next ==
    /\ \E i,j \in DOMAIN _TETrace:
        /\ \/ /\ j = i + 1
              /\ i = TLCGet("level")
        /\ at  = _TETrace[i].at
        /\ at' = _TETrace[j].at
        /\ record  = _TETrace[i].record
        /\ record' = _TETrace[j].record

\* Uncomment the ASSUME below to write the states of the error trace
\* to the given file in Json format. Note that you can pass any tuple
\* to `JsonSerialize`. For example, a sub-sequence of _TETrace.
    \* ASSUME
    \*     LET J == INSTANCE Json
    \*         IN J!JsonSerialize("BadSelf_TTrace_1798180212.json", _TETrace)

=============================================================================

 Note that you can extract this module `BadSelf_TEExpression`
  to a dedicated file to reuse `expression` (the module in the 
  dedicated `BadSelf_TEExpression.tla` file takes precedence 
  over the module `BadSelf_TEExpression` below).

---- MODULE BadSelf_TEExpression ----
EXTENDS Sequences, TLCExt, Toolbox, BadSelf, Naturals, TLC

expression == 
    [
        \* To hide variables of the `BadSelf` spec from the error trace,
        \* remove the variables below.  The trace will be written in the order
        \* of the fields of this record.
        at |-> at
        ,record |-> record
        
        \* Put additional constant-, state-, and action-level expressions here:
        \* ,_stateNumber |-> _TEPosition
        \* ,_atUnchanged |-> at = at'
        
        \* Format the `at` variable as Json value.
        \* ,_atJson |->
        \*     LET J == INSTANCE Json
        \*     IN J!ToJson(at)
        
        \* Lastly, you may build expressions over arbitrary sets of states by
        \* leveraging the _TETrace operator.  For example, this is how to
        \* count the number of times a spec variable changed up to the current
        \* state in the trace.
        \* ,_atModCount |->
        \*     LET F[s \in DOMAIN _TETrace] ==
        \*         IF s = 1 THEN 0
        \*         ELSE IF _TETrace[s].at # _TETrace[s-1].at
        \*             THEN 1 + F[s-1] ELSE F[s-1]
        \*     IN F[_TEPosition - 1]
    ]

=============================================================================



Parsing and semantic processing can take forever if the trace below is long.
 In this case, it is advised to uncomment the module below to deserialize the
 trace from a generated binary file.

\*
\*---- MODULE BadSelf_TETrace ----
\*EXTENDS IOUtils, BadSelf, TLC
\*
\*trace == IODeserialize("BadSelf_TTrace_1798180212.bin", TRUE)
\*
\*=============================================================================
\*

---- MODULE BadSelf_TETrace ----
EXTENDS BadSelf, TLC

trace == 
    <<
    ([at |-> 1,record |-> <<[kind |-> "made", party |-> "owner", art |-> "request", version |-> 0]>>]),
    ([at |-> 2,record |-> <<[kind |-> "made", party |-> "owner", art |-> "request", version |-> 0], [kind |-> "made", party |-> "author", art |-> "design", version |-> 0]>>]),
    ([at |-> 3,record |-> <<[kind |-> "made", party |-> "owner", art |-> "request", version |-> 0], [kind |-> "made", party |-> "author", art |-> "design", version |-> 0], [kind |-> "judged", party |-> "author", art |-> "design", standard |-> "request", step |-> 2, value |-> "approve", version |-> 0]>>]),
    ([at |-> 0,record |-> <<[kind |-> "made", party |-> "owner", art |-> "request", version |-> 0], [kind |-> "made", party |-> "author", art |-> "design", version |-> 0], [kind |-> "judged", party |-> "author", art |-> "design", standard |-> "request", step |-> 2, value |-> "approve", version |-> 0], [kind |-> "ended", complete |-> FALSE]>>])
    >>
----


=============================================================================

---- CONFIG BadSelf_TTrace_1798180212 ----

INVARIANT
    _inv

CHECK_DEADLOCK
    \* CHECK_DEADLOCK off because of PROPERTY or INVARIANT above.
    FALSE

INIT
    _init

NEXT
    _next

CONSTANT
    _TETrace <- _trace

ALIAS
    _expression
=============================================================================
\* Generated on Fri Dec 25 06:30:12 UTC 2026