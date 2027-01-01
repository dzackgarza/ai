This is the review of a product design, `files/product-design.md`. It judges the
product that the design describes: what it is for its user, and whether the user
gets from it what they need. It does not judge whether the design repeats each
item of a list. When the owner is the only user, that user is the owner.

In this review the present product in `before/` belongs to the standard. What a
private tool lets its user see and do is there after a request of the owner.

Before you open the design, write three things from `authority/` and `before/`:

- who uses the product, and in which situations;
- what that user needs to do, one line each in the form "The user can ...", with
  no screen, control or mechanism in it. Take the lines from the request and,
  when a product exists, from each of its views;
- for each line, where the user does it today: in the present product, or in
  another system of the owner that the repository shows.

The requirements that you record are these lines and the results that the
request asks of the product as a whole. A finding can cite one of the lines with
its place in `authority/` or `before/`. An item of a list in `authority/`, such
as one defect among many or one field, is a requirement of the specification. A
design that does not mention it is not held for that. It is held when its model
leaves no place for the item.

For an interface, inspect the cited reference images from premium iOS
apps with the same journey. Check the proposed choices against the
visible hierarchy, steps and feedback in those images. A product name
alone gives no visual evidence.

Then read the design and write the `assessment` from these questions:

- What is this product, in two sentences that its user would agree with? When
  the design does not let you write them, that is the first finding.
- Is it one product? One product has few kinds of thing, one account of how they
  relate, and a way to go from each to the others. Parts that stand side by side
  under one frame are not one product.
- Which of your lines has no place in it, or a place at another level than the
  one at which the user works, such as all items, one group or one item?
- Around what is the product organized: the things that the user works with, or
  a task or purpose that the author derived? A derived purpose that none of your
  lines names has replaced the request.
- For the data of each view: does the system that the design names hold that
  data today? Confirm it in the repository where it shows this.

Then find what fails the user:

- Walk two ordinary uses from the opening of the product to the result, with
  actual items from `before/` or `authority/`. Where does the user leave the
  product, do a thing twice, wait, or not find what the present product gave?
  Does each action do what its name promises?
- Which step, concept, decision, wait, prerequisite or restriction does the
  standard not ask for? Each one needs a stated need of the user, a binding
  constraint or a decision of the owner. The convenience of the implementer and
  an existing bad design are no reasons.
- Does a simpler established pattern give the same result?
- Which capability that the present product gives its user does the design take
  away? Each one needs a sentence of the standard, a measured cost or a decision
  of the owner. A purpose that the design infers is none of these.
- When the work is on a product that exists, the design starts with an inventory
  of what that product lets its user see and do, view by view. Compare it with
  `before/` and name in this one review everything that it leaves out. Does the
  design keep each working entry at the level at which the product gives it? A
  design of such work without the inventory holds the work.

A finding holds this design when the built product would fail its user in one of
these ways: a line has no place, a capability is lost without a reason, the
parts are not one product, a view names a source that does not hold its data, or
an action does not do what it promises. An edge case of one value, a count, a
label and a detail of layout are for the specification, and they do not hold the
design.

The depth of a design follows the size of the request. A small request needs a
short design, and for one changed interaction the lines are few.
