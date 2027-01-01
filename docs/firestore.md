# Firestore compatibility trial

Use [Firestore Enterprise with MongoDB compatibility](https://docs.cloud.google.com/firestore/mongodb-compatibility/docs/supported-features-80) for the MongoDB drivers. The provider uses FIRESTORE_NATIVE as the database type with the Enterprise MongoDB API explicitly enabled. The native Firestore API is disabled. No MongoDB container or Atlas account is needed.

Keep database IDs from the Azure runtime. Each has its own endpoint and credentials. Only the first eligible database in a project receives [free usage](https://cloud.google.com/firestore/enterprise/pricing). Creating Users alone first controls the order in a fresh project. Stored data, indexes and operations in the other two databases can incur charges even with very little traffic.

## Test one service at a time

1. Follow [Google's connection instructions](https://docs.cloud.google.com/firestore/mongodb-compatibility/docs/connect) for a database-scoped SCRAM user. Keep credentials outside Git and Terraform state. Use the database endpoint on port 443, the matching database ID as path and percent-encoded credentials. Set loadBalanced=true, tls=true, retryWrites=false and authMechanism=SCRAM-SHA-256. Do not copy Azure replica set parameters.
2. Run the pinned Users image against ecommerce-store-users-db with MongoDbSettings__ConnectionString, MongoDbSettings__DatabaseName and MongoDbSettings__InitializeOnStartup=true. Verify index creation on two successive starts. Check /health/ready. Both [Users](https://github.com/MichalBoczula/ECommerceStoreUsers/blob/HEAD/src/ECommerceStoreUsers.Infrastructure/Health/MongoReadinessHealthCheck.cs) and [Orders](https://github.com/MichalBoczula/ECommerceStoreInvoice/blob/HEAD/src/ECommerceStoreInvoice.Infrastructure/Health/MongoReadinessHealthCheck.cs) issue admin hello and expect setName or isdbgrid, a writable primary and a session timeout. If those checks fail, record sanitized results and test transaction capability before adapting the probes. Keep readiness meaningful.
3. Create and update a test user. Confirm one history entry, duplicate rejection and rollback on a conflicting write. Verify that unique indexes have finished building.
4. Add orders to the existing set. Use ecommerce-store-invoice-db with its own URI and the same .NET setting names. With Products and invoice storage configured, check that checkout commits order, snapshots and cart clearing together. Verify rollback with a failed write.
5. Add payments to the set. Use PAYMENTS_MONGODB_CONNECTION_STRING and PAYMENTS_MONGODB_DATABASE_NAME=ecommerce-store-payments-db. Confirm unique order IDs, payment history and duplicate webhook handling using Stripe test mode. Verify a repeated fulfillment run creates no second invoice.

Record image digest, driver version, region and observed results before declaring compatibility. A passing Terraform test only checks infrastructure configuration.
