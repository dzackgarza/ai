---- MODULE BadStale_TTrace_1798180213 ----
EXTENDS Sequences, BadStale, TLCExt, Toolbox, Naturals, TLC

_expression ==
    LET BadStale_TEExpression == INSTANCE BadStale_TEExpression
    IN BadStale_TEExpression!expression
----

_trace ==
    LET BadStale_TETrace == INSTANCE BadStale_TETrace
    IN BadStale_TETrace!trace
----

_inv ==
    ~(
        TLCGet("level") = Len(_TETrace)
        /\
        at = (0)
        /\
        record = (<<[kind |-> "made", party |-> "owner", art |-> "request", version |-> 0], [kind |-> "made", party |-> "author", art |-> "design", version |-> 0], [kind |-> "judged", party |-> "reviewer", art |-> "design", standard |-> "request", step |-> 2, value |-> "approve", version |-> 0], [kind |-> "made", party |-> "author", art |-> "design", version |-> 1], [kind |-> "delivered", art |-> "design", version |-> 1], [kind |-> "ended", complete |-> TRUE]>>)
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
    \*         IN J!JsonSerialize("BadStale_TTrace_1798180213.json", _TETrace)

=============================================================================

 Note that you can extract this module `BadStale_TEExpression`
  to a dedicated file to reuse `expression` (the module in the 
  dedicated `BadStale_TEExpression.tla` file takes precedence 
  over the module `BadStale_TEExpression` below).

---- MODULE BadStale_TEExpression ----
EXTENDS Sequences, BadStale, TLCExt, Toolbox, Naturals, TLC

expression == 
    [
        \* To hide variables of the `BadStale` spec from the error trace,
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
\*---- MODULE BadStale_TETrace ----
\*EXTENDS IOUtils, BadStale, TLC
\*
\*trace == IODeserialize("BadStale_TTrace_1798180213.bin", TRUE)
\*
\*=============================================================================
\*

---- MODULE BadStale_TETrace ----
EXTENDS BadStale, TLC

trace == 
    <<
    ([at |-> 1,record |-> <<[kind |-> "made", party |-> "owner", art |-> "request", version |-> 0]>>]),
    ([at |-> 2,record |-> <<[kind |-> "made", party |-> "owner", art |-> "request", version |-> 0], [kind |-> "made", party |-> "author", art |-> "design", version |-> 0]>>]),
    ([at |-> 3,record |-> <<[kind |-> "made", party |-> "owner", art |-> "request", version |-> 0], [kind |-> "made", party |-> "author", art |-> "design", version |-> 0], [kind |-> "judged", party |-> "reviewer", art |-> "design", standard |-> "request", step |-> 2, value |-> "approve", version |-> 0]>>]),
    ([at |-> 4,record |-> <<[kind |-> "made", party |-> "owner", art |-> "request", version |-> 0], [kind |-> "made", party |-> "author", art |-> "design", version |-> 0], [kind |-> "judged", party |-> "reviewer", art |-> "design", standard |-> "request", step |-> 2, value |-> "approve", version |-> 0]>>]),
    ([at |-> 5,record |-> <<[kind |-> "made", party |-> "owner", art |-> "request", version |-> 0], [kind |-> "made", party |-> "author", art |-> "design", version |-> 0], [kind |-> "judged", party |-> "reviewer", art |-> "design", standard |-> "request", step |-> 2, value |-> "approve", version |-> 0], [kind |-> "made", party |-> "author", art |-> "design", version |-> 1]>>]),
    ([at |-> 6,record |-> <<[kind |-> "made", party |-> "owner", art |-> "request", version |-> 0], [kind |-> "made", party |-> "author", art |-> "design", version |-> 0], [kind |-> "judged", party |-> "reviewer", art |-> "design", standard |-> "request", step |-> 2, value |-> "approve", version |-> 0], [kind |-> "made", party |-> "author", art |-> "design", version |-> 1], [kind |-> "delivered", art |-> "design", version |-> 1]>>]),
    ([at |-> 0,record |-> <<[kind |-> "made", party |-> "owner", art |-> "request", version |-> 0], [kind |-> "made", party |-> "author", art |-> "design", version |-> 0], [kind |-> "judged", party |-> "reviewer", art |-> "design", standard |-> "request", step |-> 2, value |-> "approve", version |-> 0], [kind |-> "made", party |-> "author", art |-> "design", version |-> 1], [kind |-> "delivered", art |-> "design", version |-> 1], [kind |-> "ended", complete |-> TRUE]>>])
    >>
----


=============================================================================

---- CONFIG BadStale_TTrace_1798180213 ----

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
\* Generated on Fri Dec 25 06:30:14 UTC 2026