# Bookstore Database — SQL & MongoDB

Full database system for a bookstore built in both 
SQLite and MongoDB.

## SQL (SQLite)
- Multi-table schema: Books, Customers, Orders, 
  Order Lines, Shipping, Addresses
- Complex queries: multi-table joins, aggregations,
  EXISTS/NOT EXISTS subqueries, top-N analysis,
  shipping breakdown with percentages

## MongoDB
- 3 collections: Books, Customers, Orders
- Embedded documents for publisher, language, 
  shipping and address
- Arrays for order lines, order history and authors

## Files
- queries.sql — SQL queries with results
- gravity.db — SQLite database
- books.json, customers.json, orders.json — MongoDB data
- mongodb_schema.md — document schema design

## Tools
SQLite, MongoDB, SQL, NoSQL, Python
