with payments as (

    select * from {{ ref('stg_stripe__payments') }}

)

select
    order_id,
    sum(case when payment_status = 'success' then payment_amount end) as amount

from payments

group by 1
