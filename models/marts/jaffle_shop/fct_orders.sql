with payments as (

     select * from {{ ref('stg_stripe__payments') }}

),

orders as (

    select * from {{ ref('stg_jaffle_shop__orders') }}

),

final as (

    select
        order_id,
        customer_id,
        amount

    from orders

    left join payments using (order_id)

)

select * from final