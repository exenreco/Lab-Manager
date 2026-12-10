// Only enabled for the explicitly configured closed-testing build.
// The verifier cannot authenticate or unlock any other local account.
const reviewAccountEnabled = bool.fromEnvironment('LAB_MANAGER_REVIEW_ACCOUNT');
const reviewUsername = 'play-review';
const reviewSalt = '5V2OgqrPEn8K3O6YFrZDI0vdvRfvTObm697aJak6Ew4=';
const reviewPasswordHash = '0iF5GEjVnhV+kASJTNw8KQ0MC8Q2i4j0H2bQLyH+9gE=';
