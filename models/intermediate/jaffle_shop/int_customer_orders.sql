with orders as (

    select * from {{ ref('stg_jaffle_shop__orders') }}

),

order_payments as (

    select * from {{ ref('int_order_payments') }}

),

orders_with_amount as (

    select
        orders.order_id,
        orders.customer_id,
        orders.order_date,
        coalesce(order_payments.amount, 0) as amount

    from orders

    left join order_payments using (order_id)

)

select
    customer_id,
    min(order_date) as first_order_date,
    max(order_date) as most_recent_order_date,
    count(order_id) as number_of_orders,
    sum(amount) as lifetime_value

from orders_with_amount

group by 1
