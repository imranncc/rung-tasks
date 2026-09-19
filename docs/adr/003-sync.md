# Why I test completion from the phone

My Mac could send changes while my iPhone stopped receiving them. The failure surfaced as a batch error. The completion flag existed in CloudKit, but the timestamp written on completion was missing. Testing only from the Mac missed the operation that produced the error.

The schema repair added the timestamp as a date field. Successful Mac exports after that repair answered one question. I still need a phone completion observed on the Mac to close the loop.

A single green sync indicator would hide this distinction. Rung tracks the two directions separately, keeps the previous success after a failure and reports an unavailable upload count if the local diagnostic cannot be read. The queue estimate depends on private store structure and may stop working. Its absence tells me nothing about delivery.

A prior import does not establish that this device has the newest data. Bulk resend rewrites modification dates. Prefer a normal save and compare both copies before considering any recovery that changes every row.
